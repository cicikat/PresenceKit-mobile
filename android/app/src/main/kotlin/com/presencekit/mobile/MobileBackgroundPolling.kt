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



    internal fun MobileNotificationService.runOneShotPoll(startId: Int) {
        val epoch = pollGeneration.get()
        if (servicePrefs().getBoolean("mobileAppInForeground", false)) {
            cancelSupplementalPoll()
            if (!foregroundStarted) stopForegroundAndSelf(startId)
            return
        }
        if (consumerSource == MobileNotificationService.ConsumerSource.RELAY) {
            cancelSupplementalPoll()
            if (!foregroundStarted) stopForegroundAndSelf(startId)
            return
        }
        val started = synchronized(pollStateLock) {
            if (pollInFlight) {
                false
            } else {
                pollInFlight = true
                true
            }
        }
        if (!started) {
            scheduleSupplementalPoll(supplementalPollIntervalMs, epoch)
            return
        }
        Thread {
            try {
                if (pollGeneration.get() != epoch || FcmPush.foreground) return@Thread
                val ok = pollOnce(allowRelayFallback = true)
                if (epoch == pollGeneration.get()) updateForegroundNotification(if (ok) "online" else "offline")
            } finally {
                synchronized(pollStateLock) {
                    pollInFlight = false
                }
                resumePendingRelaySignalPoll()
                if (consumerSource != MobileNotificationService.ConsumerSource.RELAY && shouldScheduleSupplementalPoll()) {
                    scheduleSupplementalPoll(supplementalPollIntervalMs, epoch)
                }
            }
        }.apply {
            name = "companion-mobile-one-shot-poll"
            start()
        }
    }

    internal fun MobileNotificationService.runConnectedSafetyPoll() {
        val epoch = pollGeneration.get()
        val started = synchronized(pollStateLock) {
            if (pollInFlight) {
                relaySignalPollPending = true
                false
            } else {
                pollInFlight = true
                true
            }
        }
        if (!started) {
            scheduleSupplementalPoll(supplementalPollIntervalMs, epoch, relaySafety = true)
            return
        }
        Thread {
            try {
                if (!pollOnce(allowRelayFallback = true, allowRelayConnected = true) && backgroundPullRetryable()) {
                    synchronized(pollStateLock) { relaySignalPollPending = true }
                }
            } finally {
                synchronized(pollStateLock) {
                    pollInFlight = false
                }
                resumePendingRelaySignalPoll()
                if (running && consumerSource == MobileNotificationService.ConsumerSource.RELAY) {
                    scheduleSupplementalPoll(supplementalPollIntervalMs, epoch, relaySafety = true)
                }
            }
        }.apply {
            name = "companion-mobile-relay-safety-poll"
            start()
        }
    }

    internal fun MobileNotificationService.shouldScheduleSupplementalPoll(): Boolean {
        val prefs = servicePrefs()
        val baseUrl = backendBaseUrl()
        return !FcmPush.foreground && !prefs.getBoolean("mobileAppInForeground", false) &&
            prefs.getBoolean("backgroundNotificationsEnabled", false) &&
            BackendSecurityPolicy.adminToken(this, prefs).isNotBlank() &&
            baseUrl != null &&
            BackendSecurityPolicy.isAllowedBaseUrl(baseUrl, prefs)
    }

    internal fun MobileNotificationService.scheduleSupplementalPoll(
        delayMs: Long,
        epoch: Int = pollGeneration.get(),
        relaySafety: Boolean = false,
    ): Unit = synchronized(this) {
        if (epoch != pollGeneration.get() || !foregroundStarted || FcmPush.foreground ||
            !MobileNotificationService.isServiceRunning || !servicePrefs().getBoolean(NotificationBar.ENABLED, false)
        ) return
        if (relaySafety && (!running || consumerSource != MobileNotificationService.ConsumerSource.RELAY)) return
        runCatching {
            val manager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val triggerAt = SystemClock.elapsedRealtime() + delayMs
            val operation = PendingIntent.getForegroundService(
                this,
                MobileNotificationService.supplementalPollRequestCode,
                Intent(this, MobileNotificationService::class.java).apply {
                    putExtra(MobileNotificationService.scheduledOneShotExtra, true)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !manager.canScheduleExactAlarms()) {
                manager.setAndAllowWhileIdle(
                    AlarmManager.ELAPSED_REALTIME_WAKEUP,
                    triggerAt,
                    operation,
                )
            } else {
                manager.setExactAndAllowWhileIdle(
                    AlarmManager.ELAPSED_REALTIME_WAKEUP,
                    triggerAt,
                    operation,
                )
            }
            // Same PendingIntent, different purpose: a connected watchdog must not
            // block the first compensating pull once the relay goes away.
            fallbackPollScheduled = !relaySafety
            Log.d(tag, "scheduled supplemental poll in ${delayMs / 60_000} minutes")
        }.onFailure { error ->
            val reason = "supplemental poll schedule failed: ${error.javaClass.simpleName}"
            recordBackgroundError(reason)
            Log.e(tag, reason, error)
        }
        Unit
    }

    internal fun MobileNotificationService.cancelSupplementalPoll() = synchronized(this) {
        MobileNotificationService.cancelScheduledFallback(this)
        fallbackPollScheduled = false
    }

    internal fun MobileNotificationService.pollOnce(
        allowRelayFallback: Boolean = false,
        allowRelayConnected: Boolean = false,
    ): Boolean {
        val prefs = servicePrefs()
        val gen = pollGeneration.get()
        if (prefs.getBoolean(NotificationBar.MIGRATED, false) &&
            (FcmPush.foreground || !prefs.getBoolean(NotificationBar.ENABLED, false))) return false
        if (!allowRelayConnected && consumerSource == MobileNotificationService.ConsumerSource.RELAY ||
            running && !allowRelayFallback
        ) {
            return true
        }
        prefs.edit().putLong("lastBackgroundPollAt", System.currentTimeMillis()).apply()
        val token = BackendSecurityPolicy.adminToken(this, prefs)
        val baseUrl = backendBaseUrl()
        if (token.isBlank()) {
            recordBackgroundError("token invalid: missing credential")
            running = false
            stopSelf()
            return false
        }
        if (baseUrl == null || !BackendSecurityPolicy.isAllowedBaseUrl(baseUrl, prefs)) {
            recordBackgroundError("origin rejected")
            running = false
            stopSelf()
            return false
        }
        if (scopeInsufficientToken == token) {
            // 同一 token 已确认 scope 不足；跳过本次真实请求，避免继续刷审计日志/触发 429。
            return false
        }
        try {
            Log.d(tag, "polling $baseUrl")
            postScreenContext(baseUrl, token)
            val activation = JSONObject(postJson("$baseUrl/mobile/activate", "{}", token))
            if (!activation.optBoolean("ok") || !activation.optBoolean("active")) {
                throw IOException(activation.optString("error", "mobile channel is not active"))
            }
            if (pollGeneration.get() != gen ||
                !allowRelayConnected && consumerSource == MobileNotificationService.ConsumerSource.RELAY
            ) {
                Log.d(tag, "poll generation changed before fallback poll request")
                return true
            }
            // signal 和补偿均非阻塞拉取，有界分页排空，不维持长轮询。
            val store = MobileDeliveryStateStore.of(prefs)
            store.bindCursorScope(
                BackendSecurityPolicy.originFor(baseUrl),
                BackendSecurityPolicy.ownerUserId(prefs).ifBlank { null },
            )
            // Drain up to the queue bound (500), so one wake cannot strand
            // newer messages behind the first page until the next alarm.
            for (batch in 0 until 10) {
                val lastAckedSeq = store.lastAckedSeq()
                val afterQuery = if (lastAckedSeq == null) "" else "&after=$lastAckedSeq"
                val pollStartedAt = System.currentTimeMillis()
                val body = pollJson("$baseUrl/mobile/poll?limit=50$afterQuery", token)
                val pollFinishedAt = System.currentTimeMillis()
                val decoded = JSONObject(body)
                if (!decoded.optBoolean("ok") || !decoded.optBoolean("active")) {
                    throw IOException(decoded.optString("error", "mobile channel is not active"))
                }
                val messages = decoded.optJSONArray("messages") ?: throw JSONException("messages missing")
                Log.d(tag, "received ${messages.length()} messages")
                if (pollGeneration.get() != gen) {
                    // onDestroy() 已调用，此轮结果属于僵尸轮次，丢弃避免前台串台。
                    Log.d(tag, "poll generation stale (gen=$gen), discarding ${messages.length()} messages")
                    return true
                }
                var batchMaxSeq: Long? = null
                for (i in 0 until messages.length()) {
                    if (pollGeneration.get() != gen ||
                        !allowRelayConnected && consumerSource == MobileNotificationService.ConsumerSource.RELAY
                    ) {
                        Log.d(tag, "stopping stale poll delivery at message index=$i")
                        break
                    }
                    val item = messages.optJSONObject(i) ?: continue
                    MobileDeliveryTrace.mark(prefs, item, "poll_started", pollStartedAt)
                    MobileDeliveryTrace.mark(prefs, item, "poll_received", pollFinishedAt)
                    consumeMobileMessage(item, "poll")
                    if (item.has("seq") && !item.isNull("seq")) {
                        val seq = item.optLong("seq", Long.MIN_VALUE)
                        if (seq != Long.MIN_VALUE && (batchMaxSeq == null || seq > batchMaxSeq!!)) {
                            batchMaxSeq = seq
                        }
                    }
                }
                if (batchMaxSeq != null) {
                    val ack = JSONObject(postJson(
                        "$baseUrl/mobile/ack",
                        JSONObject().put("ack_seq", batchMaxSeq).toString(),
                        token,
                    ))
                    if (!ack.optBoolean("ok")) {
                        throw IOException(ack.optString("error", "mobile acknowledgement failed"))
                    }
                    store.advanceAck(batchMaxSeq)
                    for (index in 0 until messages.length()) {
                        val item = messages.optJSONObject(index) ?: continue
                        MobileDeliveryTrace.mark(prefs, item, "ack_received")
                    }
                }
                if (messages.length() < 50 || pollGeneration.get() != gen) break
            }
            if (!timeoutTriggered) {
                recordBackgroundError(notificationPermissionError())
            }
            return true
        } catch (error: Exception) {
            if (pollGeneration.get() != gen ||
                !allowRelayConnected && consumerSource == MobileNotificationService.ConsumerSource.RELAY
            ) {
                Log.d(tag, "stale poll interrupted after consumer source changed")
                return true
            }
            val reason = readablePollError(error)
            if (!timeoutTriggered) {
                recordBackgroundError(reason)
            }
            if (reason == "token scope insufficient") {
                scopeInsufficientToken = token
            }
            Log.w(tag, "background poll failed: $reason", error)
            return false
        }
    }

    internal fun MobileNotificationService.backgroundPullRetryable(): Boolean {
        val error = servicePrefs().getString("lastBackgroundError", null).orEmpty()
        return error != "token invalid" && error != "token scope insufficient" && error != "origin rejected"
    }

    internal fun MobileNotificationService.waitForRetry(delayMs: Long, network: Int = networkGeneration.get()) {
        Log.d(tag, "retrying background consumer in ${delayMs / 1000.0}s")
        var remainingMs = delayMs
        while (running && remainingMs > 0 && networkGeneration.get() == network) {
            val sleepMs = remainingMs.coerceAtMost(500L)
            try {
                Thread.sleep(sleepMs)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                return
            }
            remainingMs -= sleepMs
        }
    }

    internal fun MobileNotificationService.readablePollError(error: Exception): String {
        if (error is JSONException) return "parse failed"
        if (error is SocketTimeoutException) return "network timeout"
        if (error is UnknownHostException) return "network unavailable: host not found"
        if (error is ConnectException) return "network unavailable: connection failed"
        val message = error.message.orEmpty()
        if (error is IOException && message.contains("HTTP 401")) return "token invalid"
        if (error is IOException && message.contains("HTTP 403")) return "token scope insufficient"
        if (error is IOException && message.startsWith("HTTP ")) return "backend error: $message"
        if (error is IOException) return "network failed"
        return "poll failed: ${error.javaClass.simpleName}"
    }

    internal fun MobileNotificationService.readableRelayError(error: Exception): String {
        if (error is SocketTimeoutException) return "relay heartbeat timeout"
        if (error is UnknownHostException) return "relay network unavailable: host not found"
        if (error is ConnectException) return "relay network unavailable: connection failed"
        val message = error.message.orEmpty()
        if (error is IOException && message.matches(Regex("HTTP [0-9]{3}"))) {
            return "subscription failed: $message"
        }
        if (error is IOException) return "relay network failed"
        return "relay failed: ${error.javaClass.simpleName}"
    }
