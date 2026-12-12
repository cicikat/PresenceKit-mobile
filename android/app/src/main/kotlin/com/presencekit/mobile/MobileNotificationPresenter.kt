package com.presencekit.mobile

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.BufferedReader
import java.io.File
import java.io.IOException
import java.io.InputStreamReader
import java.net.ConnectException
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import java.net.URL
import java.util.concurrent.atomic.AtomicInteger



    internal fun MobileNotificationService.createNotificationChannel() {
        NotificationChannels.ensure(this)
    }

    private data class BarContent(
        val key: String,
        val title: String,
        val status: String,
        val avatar: File?,
    )

    private fun MobileNotificationService.barContent(text: String): BarContent {
        val prefs = servicePrefs()
        val origin = BackendSecurityPolicy.originFor(prefs.getString("backendBaseUrl", "").orEmpty()).orEmpty()
        val owner = BackendSecurityPolicy.ownerUserId(prefs)
        val selected = prefs.getString("sessionCharacterId.$origin|$owner", null)?.trim().orEmpty()
        val slot = if (selected.isBlank()) "profileDisplayName" else "profileDisplayName.$selected"
        val resolved = prefs.getString("cachedCharacterDisplayName.$origin|$owner|$selected", null)
        val title = prefs.getString(slot, null)?.trim().orEmpty()
            .ifBlank { resolved?.trim().orEmpty() }
            .ifBlank { "TA" }
        val avatar = when {
            selected.isBlank() -> File(filesDir, "profile_avatar.png")
            selected.length <= 64 && selected.all { it.isLetterOrDigit() || it in "_-." } ->
                File(filesDir, "profile_avatar_$selected.png")
            else -> null
        }?.takeIf { it.isFile }
        val status = getString(
            when (text) {
                "online", "connected", "中继已连接" -> R.string.pk_bar_online
                "offline", "中继不可用，已安排周期补偿" -> R.string.pk_bar_offline
                else -> R.string.pk_bar_connecting
            },
        )
        val key = listOf(origin, owner, selected, title, status, avatar?.lastModified(), avatar?.length()).joinToString("\u0000")
        return BarContent(key, title, status, avatar)
    }

    private fun File.barBitmap(): Bitmap? = runCatching {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(absolutePath, options)
        val longest = maxOf(options.outWidth, options.outHeight)
        if (longest !in 1..32768) return@runCatching null
        options.inJustDecodeBounds = false
        options.inSampleSize = 1
        while (longest / options.inSampleSize > 256) options.inSampleSize *= 2
        BitmapFactory.decodeFile(absolutePath, options)
    }.getOrNull()

    internal fun MobileNotificationService.ensureForeground(text: String) {
        synchronized(this) {
            if (foregroundStarted) return
            val bar = barContent(text)
            startForeground(foregroundId, buildForegroundNotification(bar))
            foregroundStarted = true
            lastForegroundText = bar.key
            servicePrefs().edit().putBoolean("backgroundNotificationServiceRunning", true).apply()
        }
    }

    internal fun MobileNotificationService.buildForegroundNotification(text: String) =
        buildForegroundNotification(barContent(text))

    private fun MobileNotificationService.buildForegroundNotification(bar: BarContent) =
        notificationBuilder(serviceChannelId)
            .setSmallIcon(R.drawable.ic_pk_status)
            .setContentTitle(bar.title)
            .setContentText(bar.status)
            .apply { bar.avatar?.barBitmap()?.let { setLargeIcon(it) } }
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setLocalOnly(true)
            .setCategory(android.app.Notification.CATEGORY_SERVICE)
            .setPriority(android.app.Notification.PRIORITY_LOW)
            .setContentIntent(openAppIntent())
            .build()

    internal fun MobileNotificationService.deliverBackgroundMessage(
        item: JSONObject?,
        content: String,
        behavior: JSONObject?,
        charId: String?,
    ) {
        val overlay = overlayRequestFor(behavior)
        if (overlay != null && showBehaviorOverlay(content, overlay)) {
            if (item != null) MobileDeliveryTrace.mark(servicePrefs(), item, "overlay_shown")
            return
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val blocked = notificationPermissionError() != null ||
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(messageChannelId)?.importance == NotificationManager.IMPORTANCE_NONE
        handleIncomingMessage(content, charId)
        if (item != null) MobileDeliveryTrace.mark(
            servicePrefs(), item, "notification_submitted",
            outcome = if (blocked) "blocked_by_settings" else "ok",
        )
    }

    internal fun MobileNotificationService.handleIncomingMessage(content: String, charId: String?) {
        val now = System.currentTimeMillis()
        showMessageNotification(content, charId)
        servicePrefs()
            .edit()
            .putLong("lastMessageNotificationAt", now)
            .putInt("suppressedMessageNotifications", 0)
            .remove("lastNotificationSuppressReason")
            .apply()
    }

    internal fun MobileNotificationService.overlayRequestFor(behavior: JSONObject?): MobileNotificationService.OverlayRequest? {
        if (behavior == null) return null
        val mode = MobileNotificationService.modeFor(
            behavior.optString("behavior_id"),
            behavior.optString("kind"),
            behavior.optString("delivery"),
            behavior.optString("level"),
        ) ?: return null
        val route = if (mode == "lock" || mode == "order" || mode == "control") "action" else "presence"
        val taskId = if (mode == "control") behavior.optString("task_id").ifBlank { null } else null
        val task = if (mode == "control") behavior.optString("task").ifBlank { null } else null
        return MobileNotificationService.OverlayRequest(mode, route, taskId, task)
    }

    internal fun MobileNotificationService.showBehaviorOverlay(content: String, request: MobileNotificationService.OverlayRequest): Boolean {
        if (!canDrawOverlays()) {
            Log.d(tag, "overlay skipped: missing permission route=${request.route}")
            return false
        }
        val started = runCatching {
            startService(
                Intent(this, FloatingBubbleService::class.java).apply {
                    putExtra("mode", request.mode)
                    putExtra("message", content)
                    putExtra("target", "meituan")
                    request.taskId?.let { putExtra("task_id", it) }
                    request.task?.let { putExtra("task", it) }
                },
            )
        }.getOrNull()
        if (started == null) return false
        Log.d(tag, "overlay shown route=${request.route} mode=${request.mode}")
        return true
    }

    internal fun MobileNotificationService.canDrawOverlays(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
    }

    internal fun MobileNotificationService.updateForegroundNotification(text: String) {
        synchronized(this) {
            if (!foregroundStarted) return
            val bar = barContent(text)
            if (lastForegroundText == bar.key) return
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(foregroundId, buildForegroundNotification(bar))
            lastForegroundText = bar.key
        }
    }

    internal fun MobileNotificationService.characterDisplayName(charId: String?): String {
        val prefs = servicePrefs()
        val scoped = charId?.trim().orEmpty()
        if (scoped.isNotEmpty()) {
            val local = prefs.getString("profileDisplayName.$scoped", null)?.trim().orEmpty()
            if (local.isNotBlank()) return local
        }
        val cached = prefs.getString("cachedCharacterDisplayName", null)?.trim().orEmpty()
        return cached.ifBlank { "TA" }
    }

    internal fun MobileNotificationService.avatarBitmap(charId: String?): Bitmap? {
        val scoped = charId?.trim().orEmpty()
            .filter { ch -> ch.isLetterOrDigit() || ch == '_' || ch == '-' || ch == '.' }
            .take(64)
        val file = if (scoped.isEmpty()) {
            File(filesDir, "profile_avatar.png")
        } else {
            File(filesDir, "profile_avatar_$scoped.png")
        }
        if (file.exists()) {
            return runCatching { BitmapFactory.decodeFile(file.absolutePath) }.getOrNull()
        }
        val fallback = File(filesDir, "profile_avatar.png")
        if (!fallback.exists()) return null
        return runCatching { BitmapFactory.decodeFile(fallback.absolutePath) }.getOrNull()
    }

    internal fun MobileNotificationService.notificationPreviewText(content: String): String {
        val firstParagraph = content
            .split(Regex("\n+"))
            .map { it.trim() }
            .firstOrNull { it.isNotEmpty() }
            ?: content.trim()
        return if (firstParagraph.length > notificationPreviewMaxChars) {
            firstParagraph.take(notificationPreviewMaxChars - 1) + "\u2026"
        } else {
            firstParagraph
        }
    }

    internal fun MobileNotificationService.showMessageNotification(content: String, charId: String?) {
        MessageEdgeService.alert()
        if (MessageBubble.post(this, openAppIntent())) return
        val id = 20000 + (notificationIndex.getAndIncrement() % 1000)
        val preview = notificationPreviewText(content)
        val displayName = characterDisplayName(charId)
        val avatar = avatarBitmap(charId)
        val builder = notificationBuilder(messageChannelId)
            .setSmallIcon(android.R.drawable.ic_dialog_email)
            .setContentTitle(displayName)
            .setContentText(preview)
            .setAutoCancel(true)
            .setContentIntent(openAppIntent())
        if (avatar != null) {
            builder.setLargeIcon(avatar)
        }
        // MessagingStyle renders the sender's avatar on the left like a chat
        // bubble (Person requires API 28+); older devices keep the plain
        // BigTextStyle + setLargeIcon() from before \u2014 avatar still shows, just
        // on the right instead of the left. Both styles use the same
        // paragraph-capped `preview`, not the raw multi-paragraph `content` \u2014
        // expanding the notification must not spill the full reply either.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val sender = Person.Builder().setName(displayName).apply {
                if (avatar != null) setIcon(Icon.createWithBitmap(avatar))
            }.build()
            val me = Person.Builder().setName("").build()
            builder.setStyle(
                android.app.Notification.MessagingStyle(me)
                    .addMessage(preview, System.currentTimeMillis(), sender),
            )
        } else {
            builder.setStyle(android.app.Notification.BigTextStyle().bigText(preview))
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id, builder.build())
    }

    internal fun MobileNotificationService.notificationBuilder(channelId: String): android.app.Notification.Builder {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(this)
        }
    }

    internal fun MobileNotificationService.openAppIntent(): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            action = MobileNotificationService.openLatestMessageAction
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(this, 0, intent, flags)
    }
