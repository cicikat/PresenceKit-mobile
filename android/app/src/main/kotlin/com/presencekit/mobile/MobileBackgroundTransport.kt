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



    internal fun MobileNotificationService.notificationPermissionError(): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return "notification permission denied"
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && !manager.areNotificationsEnabled()) {
            "notifications disabled in system settings"
        } else {
            null
        }
    }

    internal fun MobileNotificationService.recordBackgroundError(reason: String?) {
        val editor = servicePrefs().edit()
        if (reason == null) {
            editor.remove("lastBackgroundError")
        } else {
            editor.putString("lastBackgroundError", reason)
        }
        editor.apply()
    }

    internal fun MobileNotificationService.recordRelayStatus(status: String, error: String?) {
        val editor = servicePrefs().edit().putString("relayConnectionStatus", status)
        if (error.isNullOrBlank()) {
            editor.remove("lastRelayError")
        } else {
            editor.putString("lastRelayError", error)
        }
        editor.apply()
    }

    internal fun MobileNotificationService.recordRelayHeartbeat() {
        servicePrefs().edit().putLong("lastRelayHeartbeatAt", System.currentTimeMillis()).apply()
    }

    internal fun MobileNotificationService.backendBaseUrl(): String? {
        val prefs = servicePrefs()
        val stored = prefs.getString("backendBaseUrl", null)?.trim().orEmpty()
        val value = (stored.ifEmpty { "http://127.0.0.1:8080" }).trimEnd('/')
        return if (BackendSecurityPolicy.originFor(value) != null) value else null
    }

    internal fun MobileNotificationService.servicePrefs() =
        getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)

    internal fun MobileNotificationService.getJson(endpoint: String, token: String): String {
        val connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            instanceFollowRedirects = false
            connectTimeout = 8000
            readTimeout = 70000
            setRequestProperty("Authorization", "Bearer $token")
        }
        try {
            val statusCode = connection.responseCode
            val stream = if (statusCode in 200..299) {
                connection.inputStream
            } else {
                connection.errorStream
            }
            val body = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }.orEmpty()
            if (statusCode !in 200..299) throw IOException("HTTP $statusCode")
            return body
        } finally {
            connection.disconnect()
        }
    }

    internal fun MobileNotificationService.pollJson(endpoint: String, token: String): String {
        val connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            instanceFollowRedirects = false
            connectTimeout = 8000
            readTimeout = 70000
            setRequestProperty("Authorization", "Bearer $token")
        }
        activePollConnection = connection
        try {
            val statusCode = connection.responseCode
            val stream = if (statusCode in 200..299) connection.inputStream else connection.errorStream
            val body = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }.orEmpty()
            if (statusCode !in 200..299) throw IOException("HTTP $statusCode")
            return body
        } finally {
            activePollConnection = null
            connection.disconnect()
        }
    }

    internal fun MobileNotificationService.consumeMobileMessage(item: JSONObject, source: String): Boolean {
        val content = item.optString("content").trim()
        val id = item.optString("id").trim()
        val prefs = servicePrefs()
        val store = MobileDeliveryStateStore.of(prefs)
        val origin = BackendSecurityPolicy.originFor(backendBaseUrl().orEmpty())
        val owner = BackendSecurityPolicy.ownerUserId(prefs).ifBlank { null }
        if (!store.acceptIncoming(item, origin, owner)) {
            if (id.isNotEmpty()) {
                Log.d(tag, "skipping already-seen $source message")
            }
            return false
        }
        MobileDeliveryTrace.mark(prefs, item, "inbox_committed")
        if (content.isNotEmpty()) deliverBackgroundMessage(
            item,
            content,
            item.optJSONObject("behavior"),
            item.optString("char_id").trim().ifEmpty { null },
        )
        return true
    }

    internal fun MobileNotificationService.relayConfig(): MobileNotificationService.RelayConfig? {
        val prefs = servicePrefs()
        return RelayLeaseManager.route(this, prefs) { manualRelayConfig() }
    }

    private fun MobileNotificationService.manualRelayConfig(): MobileNotificationService.RelayConfig? {
        val prefs = servicePrefs()
        val baseUrl = BackendSecurityPolicy.relayBaseUrl(prefs)?.trimEnd('/') ?: return null
        val topic = BackendSecurityPolicy.relayTopic(prefs) ?: return null
        if (!BackendSecurityPolicy.isAllowedRelayUrl(baseUrl, prefs) ||
            topic.length > 128 ||
            !topic.matches(Regex("[a-z0-9/_-]+"))
        ) {
            return null
        }
        return MobileNotificationService.RelayConfig(baseUrl, topic, BackendSecurityPolicy.relayToken(this, prefs))
    }

    internal fun MobileNotificationService.postJson(endpoint: String, payload: String, token: String): String {
        val bytes = payload.toByteArray(Charsets.UTF_8)
        val connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            instanceFollowRedirects = false
            connectTimeout = 8000
            readTimeout = 20000
            doOutput = true
            setRequestProperty("Authorization", "Bearer $token")
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
        }
        try {
            connection.outputStream.use { it.write(bytes) }
            val statusCode = connection.responseCode
            val stream = if (statusCode in 200..299) {
                connection.inputStream
            } else {
                connection.errorStream
            }
            val body = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }.orEmpty()
            if (statusCode !in 200..299) throw IOException("HTTP $statusCode")
            return body
        } finally {
            connection.disconnect()
        }
    }

    internal fun MobileNotificationService.postScreenContext(baseUrl: String, token: String) {
        if (!BackendSecurityPolicy.screenContextUploadEnabled(servicePrefs())) return
        val snapshot = CompanionAccessibilityService.captureScreenContext() ?: return
        if (snapshot["isBlocked"] == true) return
        val packageName = snapshot["packageName"]?.toString().orEmpty()
        val appLabel = snapshot["appLabel"]?.toString().orEmpty()
        // 不再有按 App 的文本上传白名单——唯一闸是上面的 screenContextUploadEnabled()
        // 主开关；敏感 App/密码框/敏感关键词的内容拦截仍在 captureScreenContext() 里做。
        val title = snapshot["windowTitle"]?.toString().orEmpty()
        val visible = snapshot["visibleText"] as? List<*> ?: emptyList<Any>()
        val clickable = snapshot["clickableText"] as? List<*> ?: emptyList<Any>()
        val payload = JSONObject().apply {
            put("window_seconds", 60)
            put("ts", System.currentTimeMillis() / 1000.0)
            put("sensor_version", "android_accessibility_1.0")
            put(
                "input",
                JSONObject().apply {
                    put("keystrokes", 0)
                    put("mouse_clicks", 0)
                    put("mouse_distance_px", 0)
                    put("idle_seconds", 0)
                },
            )
            put(
                "focus",
                JSONObject().apply {
                    put("app", packageName)
                    put("title_hint", title.ifBlank { appLabel })
                    put("switch_count", 0)
                },
            )
            put(
                "screen",
                JSONObject().apply {
                    put("package_name", packageName)
                    put("app_label", appLabel)
                    put("window_title", title)
                    put("visible_text", JSONArray(visible.map { it.toString() }))
                    put("clickable_text", JSONArray(clickable.map { it.toString() }))
                },
            )
        }
        runCatching {
            postJson("$baseUrl/sensor/realtime", payload.toString(), token)
        }.onFailure {
            Log.d(tag, "screen context push skipped", it)
        }
    }
