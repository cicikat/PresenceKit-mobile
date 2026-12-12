package com.presencekit.mobile

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.provider.Settings

/** The single persisted choice is distinct from a successfully promoted service. */
internal object NotificationBar {
    const val MIGRATED = "notificationBarMigrated"
    const val ENABLED = "backgroundNotificationsEnabled"
    private const val ASK = "notificationBarFirstPrompt"
    private const val START = "notificationBarStartedAt"
    private const val HINT = "notificationBarPowerHint"

    fun fresh(context: Context, prefs: SharedPreferences) = runCatching {
        val pkg = context.packageManager.getPackageInfo(context.packageName, 0)
        pkg.firstInstallTime == pkg.lastUpdateTime && !prefs.contains("backendBaseUrl") &&
            !prefs.contains(BackendSecurityPolicy.OWNER_USER_ID_KEY)
    }.getOrDefault(false)

    @Synchronized
    fun migrate(prefs: SharedPreferences, fresh: Boolean): Boolean {
        if (prefs.getBoolean(MIGRATED, false)) return true
        val first = fresh && !prefs.contains(ENABLED) && !prefs.contains("fcmEnabled")
        val selected = first || prefs.getBoolean(ENABLED, false) || prefs.getBoolean("fcmEnabled", false)
        return save(prefs, selected, first)
    }

    @Synchronized
    fun save(prefs: SharedPreferences, selected: Boolean, ask: Boolean = false): Boolean {
        val prior = listOf(MIGRATED, ENABLED, ASK).associateWith { key ->
            if (prefs.contains(key)) prefs.getBoolean(key, false) else null
        }
        if (prefs.edit().putBoolean(MIGRATED, true).putBoolean(ENABLED, selected)
                .putBoolean(ASK, ask).commit()) return true
        // Android publishes the memory copy before disk commit; restore it on failure.
        val restore = prefs.edit()
        prior.forEach { (key, value) -> if (value == null) restore.remove(key) else restore.putBoolean(key, value) }
        restore.apply()
        return false
    }

    fun gate(context: Context, prefs: SharedPreferences): String? {
        if (!prefs.getBoolean(ENABLED, false)) return "off"
        val base = prefs.getString("backendBaseUrl", null).orEmpty()
        if (!BackendSecurityPolicy.isAllowedBaseUrl(base, prefs) ||
            BackendSecurityPolicy.adminToken(context, prefs).isBlank()) return "credential"
        NotificationChannels.ensure(context)
        if (!NotificationChannels.canShowMessages(context)) return "permission"
        if (!NotificationChannels.canShowService(context)) return "channel"
        return null
    }

    fun status(context: Context, prefs: SharedPreferences): Map<String, Any> {
        val blocked = gate(context, prefs)
        val active = blocked == null && MobileNotificationService.isServiceRunning
        val route = if (!active) "off" else if (FcmPush.foreground) {
            if (MobileNotificationService.instance?.relayConfig() == null) "foregroundPoll" else "foregroundRelay"
        } else
            MobileNotificationService.instance?.route() ?: "off"
        return mapOf(
            "selected" to prefs.getBoolean(ENABLED, false),
            "active" to active,
            "state" to (blocked ?: if (active) "active" else "stopped"),
            "transport" to route,
            "powerHint" to prefs.getBoolean(HINT, false),
        )
    }

    fun markStarted(prefs: SharedPreferences) {
        prefs.edit().putLong(START, System.currentTimeMillis()).apply()
    }

    fun markStopped(prefs: SharedPreferences) {
        prefs.edit().remove(START).apply()
    }

    // Never infer OEM interference just from a failed start or a missing notification.
    fun detectKilled(context: Context, prefs: SharedPreferences) {
        if (Build.VERSION.SDK_INT < 30 || MobileNotificationService.isServiceRunning ||
            !prefs.contains(START) || prefs.contains(HINT)) return
        val since = prefs.getLong(START, 0)
        val killed = runCatching {
            context.getSystemService(ActivityManager::class.java)
                .getHistoricalProcessExitReasons(context.packageName, 0, 1).any {
                    it.processName == context.packageName && it.timestamp >= since &&
                        it.reason == ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE
                }
        }.getOrDefault(false)
        if (killed) prefs.edit().putBoolean(HINT, true).apply()
    }

    fun stop(context: Context, prefs: SharedPreferences) {
        MobileNotificationService.instance?.pauseConsumer(refresh = false)
        MobileNotificationService.isServiceRunning = false
        RelayLeaseManager.clear()
        context.stopService(Intent(context, MobileNotificationService::class.java))
        MobileNotificationService.cancelScheduledFallback(context)
        context.stopService(Intent(context, MessageEdgeService::class.java))
        MessageBubble.dismiss(context)
        markStopped(prefs)
        prefs.edit().putBoolean("backgroundNotificationServiceRunning", false).apply()
    }

    fun reconcile(runtime: NativeActivityRuntime, prefs: SharedPreferences, manual: Boolean = false) {
        if (!FcmPush.foreground || runtime.activity.isFinishing || runtime.activity.isDestroyed) return
        val blocked = gate(runtime, prefs)
        if (blocked == "off" || blocked == "credential") {
            stop(runtime, prefs)
            return
        }
        val first = prefs.getBoolean(ASK, false)
        if (first) prefs.edit().putBoolean(ASK, false).apply()
        if (blocked != null) {
            stop(runtime, prefs)
            if (first && blocked == "permission") runtime.requestNotificationPermission()
            else if (manual) recoverPermission(runtime, blocked)
            return
        }
        val service = MobileNotificationService.instance
        if (service == null || !MobileNotificationService.isServiceRunning) runtime.startMobileNotificationService()
        else service.pauseConsumer()
        MessageEdgeService.onVisible(runtime.activity)
    }

    private fun recoverPermission(runtime: NativeActivityRuntime, blocked: String) {
        if (Build.VERSION.SDK_INT >= 26 &&
            runtime.getSystemService(NotificationManager::class.java).areNotificationsEnabled()
        ) {
            val id = if (blocked == "channel") NotificationChannels.serviceSettingsChannelId(runtime)
                else NotificationChannels.MESSAGE_ID
            if (runCatching {
                    runtime.startActivity(Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                        putExtra(Settings.EXTRA_APP_PACKAGE, runtime.packageName)
                        putExtra(Settings.EXTRA_CHANNEL_ID, id)
                    })
                }.isSuccess) return
        }
        runtime.openNotificationSettings()
    }
}
