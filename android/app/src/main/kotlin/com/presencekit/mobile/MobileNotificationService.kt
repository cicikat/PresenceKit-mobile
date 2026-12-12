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

class MobileNotificationService : Service() {
    internal val tag = "CompanionMobileService"
    internal val legacyChannelId = NotificationChannels.LEGACY_ID
    internal val legacyServiceChannelId = NotificationChannels.LEGACY_SERVICE_ID
    internal val serviceChannelId = NotificationChannels.SERVICE_ID
    internal val messageChannelId = NotificationChannels.MESSAGE_ID
    internal val foregroundId = 10434
    internal val initialRetryDelayMs = 1000L
    internal val maximumRetryDelayMs = 60_000L
    internal val relayFallbackThresholdMs = 60_000L
    internal val relayReadTimeoutMs = 90_000
    internal val supplementalPollIntervalMs = 15 * 60 * 1000L
    internal val timeoutRecoveryDelayMs = 24 * 60 * 60 * 1000L + 5 * 60 * 1000L
    @Volatile internal var running = false
    @Volatile internal var pollInFlight = false
    @Volatile internal var relayInFlight = false
    @Volatile internal var relaySignalPollPending = false
    @Volatile internal var fallbackPollScheduled = false
    @Volatile internal var foregroundStarted = false
    internal var lastForegroundText: String? = null
    @Volatile internal var timeoutTriggered = false
    // scope 配错（403）对同一 token 重试没有意义，只会刷后端审计日志并可能触发 429；
    // 记住这次判定为 scope 不足的 token，同一 token 下跳过后续真实请求，直到用户换 token。
    @Volatile internal var scopeInsufficientToken: String? = null
    @Volatile internal var consumerSource = ConsumerSource.WAITING_RELAY
    @Volatile internal var relayUnavailableSince = 0L
    internal val notificationIndex = AtomicInteger(0)
    internal val pollGeneration = AtomicInteger(0)
    internal val networkGeneration = AtomicInteger(0)
    internal var networkObserver: MobileNetworkObserver? = null
    internal val pollStateLock = Any()
    @Volatile internal var activePollConnection: HttpURLConnection? = null
    @Volatile internal var activeRelayConnection: HttpURLConnection? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        networkObserver = MobileNetworkObserver(this) {
            networkGeneration.incrementAndGet()
            if (running) {
                activeRelayConnection?.disconnect()
                activePollConnection?.disconnect()
                runRelayIfIdle()
            }
        }.also { runCatching { it.start() } }
        notificationPermissionError()?.let(::recordBackgroundError)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val scheduledOneShot = intent?.getBooleanExtra(scheduledOneShotExtra, false) == true
        val debugContent = intent?.getStringExtra("debugDeliveryContent").orEmpty()
        if (debugContent.isNotBlank() && intent != null) {
            deliverDebugMessage(intent, debugContent)
            if (!running) {
                stopForegroundAndSelf(startId)
            }
            return START_NOT_STICKY
        }
        val prefs = servicePrefs()
        if (!NotificationBar.migrate(prefs, false) || NotificationBar.gate(this, prefs) != null) {
            stopForegroundAndSelf(startId)
            return START_NOT_STICKY
        }
        try {
            ensureForeground("connecting")
        } catch (error: RuntimeException) {
            recordBackgroundError("service start rejected: ${error.javaClass.simpleName}")
            stopForegroundAndSelf(startId)
            return START_NOT_STICKY
        }
        instance = this
        isServiceRunning = true
        NotificationBar.markStarted(prefs)
        if (FcmPush.foreground) pauseConsumer()
        else {
            prefs.edit().putBoolean("mobileAppInForeground", false).apply()
            background(scheduledOneShot)
        }
        return START_STICKY
    }

    internal fun route() = when {
        consumerSource == ConsumerSource.RELAY -> "relay"
        !running || fallbackPollScheduled -> "poll"
        else -> "connecting"
    }

    internal fun refreshIdentity() {
        updateForegroundNotification(if (servicePrefs().contains("lastBackgroundError")) "offline" else "online")
    }

    internal fun pauseConsumer(refresh: Boolean = true) {
        running = false
        pollGeneration.incrementAndGet()
        networkGeneration.incrementAndGet()
        consumerSource = ConsumerSource.WAITING_RELAY
        relaySignalPollPending = false
        activeRelayConnection?.disconnect()
        activePollConnection?.disconnect()
        cancelSupplementalPoll()
        fallbackPollScheduled = false
        if (refresh) refreshIdentity()
    }

    internal fun background(scheduled: Boolean = false) {
        if (FcmPush.foreground || !foregroundStarted || !isServiceRunning) return
        if (NotificationBar.gate(this, servicePrefs()) != null) {
            NotificationBar.stop(this, servicePrefs())
            return
        }
        if (scheduled) fallbackPollScheduled = false
        if (!running) {
            running = true
            timeoutTriggered = false
            startConsumerCoordinator(0)
        } else if (scheduled) {
            if (consumerSource == ConsumerSource.RELAY) runConnectedSafetyPoll()
            else runOneShotPoll(0)
        }
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        // The manifest uses specialUse, so Android should not invoke the dataSync quota callback.
        // Keep this defensive shutdown path in case a future manifest change reintroduces a quota.
        timeoutTriggered = true
        running = false
        pollGeneration.incrementAndGet()
        activeRelayConnection?.disconnect()
        activePollConnection?.disconnect()
        val reason = "dataSync foreground service time limit reached"
        recordBackgroundError(reason)
        recordRelayStatus("timeout", reason)
        servicePrefs().edit().putBoolean("backgroundNotificationServiceRunning", false).apply()
        scheduleSupplementalPoll(timeoutRecoveryDelayMs)
        Log.w(tag, "$reason; scheduled recovery poll after quota window")
        foregroundStarted = false
        stopForeground(true)
        stopSelf(startId)
    }

    internal fun deliverDebugMessage(intent: Intent, content: String) {
        val behaviorRaw = intent.getStringExtra("debugDeliveryBehavior").orEmpty()
        val behavior = runCatching {
            if (behaviorRaw.isBlank()) null else JSONObject(behaviorRaw)
        }.getOrNull()
        Log.d(tag, "debug background delivery behavior=${behavior != null}")
        if (behavior == null) {
            showMessageNotification(content, null)
            return
        }
        deliverBackgroundMessage(null, content, behavior, null)
    }

    internal fun startConsumerCoordinator(startId: Int) {
        val config = relayConfig()
        if (config == null) {
            recordRelayStatus("unconfigured", null)
            updateForegroundNotification("connecting")
            running = false
            runOneShotPoll(startId)
            return
        }
        consumerSource = ConsumerSource.WAITING_RELAY
        relayUnavailableSince = System.currentTimeMillis()
        recordRelayStatus("connecting", null)
        updateForegroundNotification("connecting")
        runRelayIfIdle()
    }

    override fun onDestroy() {
        synchronized(this) {
            foregroundStarted = false
            lastForegroundText = null
        }
        Log.d(tag, "service destroyed")
        if (instance === this) {
            instance = null
            isServiceRunning = false
            NotificationBar.markStopped(servicePrefs())
        }
        running = false
        networkObserver?.stop()
        networkObserver = null
        pollGeneration.incrementAndGet()   // 令所有在途轮次失效
        activeRelayConnection?.disconnect()
        activePollConnection?.disconnect() // 主动中断在途补偿轮询，避免服务销毁后继续消费。
        recordRelayStatus("stopped", null)
        servicePrefs().edit().putBoolean("backgroundNotificationServiceRunning", false).apply()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    internal fun stopForegroundAndSelf(startId: Int) {
        pauseConsumer(refresh = false)
        if (instance === this) isServiceRunning = false
        foregroundStarted = false
        servicePrefs().edit().putBoolean("backgroundNotificationServiceRunning", false).apply()
        stopForeground(true)
        stopSelf(startId)
    }

    // 专用于补偿轮询端点：将连接引用暴露给 onDestroy() 以便主动 disconnect()。

    companion object {
        @Volatile internal var instance: MobileNotificationService? = null
        const val openLatestMessageAction = "com.presencekit.mobile.OPEN_LATEST_MESSAGE"

        @Volatile
        var isServiceRunning: Boolean = false
            internal set

        internal const val scheduledOneShotExtra = "scheduledOneShotPoll"
        internal const val supplementalPollRequestCode = 10435

        internal fun cancelScheduledFallback(context: Context) {
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val operation = PendingIntent.getForegroundService(
                context,
                supplementalPollRequestCode,
                Intent(context, MobileNotificationService::class.java).apply {
                    putExtra(scheduledOneShotExtra, true)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            manager.cancel(operation)
        }

        // Exact whitelist \u2014 only explicit IDs and kinds trigger high-intent overlays.
        // Unknown behavior_id or kind falls through to structural fields, then returns null
        // (caller degrades to a regular notification).
        internal fun modeFor(
            behaviorId: String,
            kind: String,
            delivery: String,
            level: String,
        ): String? = when (behaviorId) {
            "lock_screen", "lock_screen_confirm" -> "lock"
            "takeout_order", "takeout_overlay" -> "order"
            "phone_control_task" -> "control"
            "presence_ping" -> "message"
            else -> when (kind) {
                "lock_screen_confirm" -> "lock"
                "takeout_overlay" -> "order"
                "overlay_message" -> "message"
                else -> when {
                    delivery == "overlay" ||
                        level == "attention_grab" ||
                        level == "direct_act" -> "message"
                    else -> null
                }
            }
        }
    }

    internal data class OverlayRequest(
        val mode: String,
        val route: String,
        val taskId: String? = null,
        val task: String? = null,
    )

    internal class RelayConfig(
        val baseUrl: String,
        val topic: String,
        val token: String?,
        val leaseId: Long = -1,
        val managed: Boolean = false,
    )

    internal enum class ConsumerSource {
        WAITING_RELAY,
        RELAY,
    }

    // Title for a background message. Prefer the envelope speaker (`char_id`)
    // so a non-current role is still named correctly; never switch the local
    // Reality session. Cached current-session name remains the fallback for
    // unscoped/legacy envelopes.

    // Banner preview budget: ~15 CJK chars/line, 2 lines max before it looks
    // cramped on a heads-up notification \u2014 measured empirically on-device, not
    // an OS constant. Set below the naive 2\u00d715=30 because 30 (29 chars + "\u2026")
    // still wrapped to 3 lines in practice \u2014 keeping a margin here instead of
    // cutting it exactly at the line budget. Only the popup is capped; the
    // in-app chat history still gets the untruncated `content`.
    internal val notificationPreviewMaxChars = 25

    // Only the first "bubble" (paragraph \u2014 same \n+ split desktop uses to turn
    // one reply into multiple chat bubbles) is ever shown in the popup; the
    // rest is truncated with an ellipsis, same as if that first paragraph
    // alone had run past the 2-line budget. Full text is one tap away in-app.

}
