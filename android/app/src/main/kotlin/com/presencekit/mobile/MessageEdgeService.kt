package com.presencekit.mobile

import android.app.Activity
import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.hardware.display.DisplayManager
import android.view.Display
import android.view.WindowManager
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings

class MessageEdgeService : Service() {
    private var window: MessageEdgeWindow? = null
    private val main = Handler(Looper.getMainLooper())
    private val permissionListener = AppOpsManager.OnOpChangedListener { _, _ ->
        main.post { if (active === this && !allowed(this)) stopSelf() }
    }

    override fun onCreate() {
        super.onCreate()
        runCatching {
            getSystemService(AppOpsManager::class.java).startWatchingMode(
                AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, packageName, permissionListener,
            )
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) {
            configureOff(this)
            stopSelf()
            return START_NOT_STICKY
        }
        if (!isSelected(this) || !allowed(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        return runCatching {
            startForeground(ID, ongoing())
            if (window == null) {
                val ui = if (Build.VERSION.SDK_INT >= 30) {
                    val display = getSystemService(DisplayManager::class.java).getDisplay(Display.DEFAULT_DISPLAY)
                    createDisplayContext(display).createWindowContext(
                        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, null,
                    )
                } else this
                val edge = MessageEdgeWindow(ui, prefs(this), ::openInbox) { stopSelf() }
                window = edge
                edge.attach()
            }
            active = this
            START_STICKY
        }.getOrElse {
            stopSelf()
            START_NOT_STICKY
        }
    }

    private fun ongoing(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.edge_on), NotificationManager.IMPORTANCE_LOW),
            )
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val immutable = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        val stop = PendingIntent.getService(this, ID, Intent(this, MessageEdgeService::class.java).setAction(STOP), immutable)
        return builder.setContentTitle(getString(R.string.app_name))
            .setContentText(getString(R.string.edge_on))
            .setSmallIcon(android.R.drawable.ic_dialog_email)
            .setContentIntent(PendingIntent.getActivity(this, ID, inbox(), immutable))
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false)
            .addAction(Notification.Action.Builder(null, getString(R.string.edge_stop), stop).build())
            .build()
    }

    private fun inbox() = Intent(this, MainActivity::class.java).apply {
        action = MobileNotificationService.openLatestMessageAction
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }

    private fun openInbox() {
        runCatching { startActivity(inbox()) }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        window?.reposition()
    }

    override fun onDestroy() {
        if (active === this) active = null
        main.removeCallbacksAndMessages(null)
        runCatching { getSystemService(AppOpsManager::class.java).stopWatchingMode(permissionListener) }
        window?.detach()
        window = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val ID = 26001
        private const val CHANNEL = "presencekit_edge"
        private const val STOP = "com.presencekit.mobile.EDGE_STOP"
        private const val ENABLED = "messageEdgeEnabled"
        @Volatile private var active: MessageEdgeService? = null

        private fun prefs(context: Context): SharedPreferences =
            context.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)

        fun isSelected(context: Context) = prefs(context).getBoolean(ENABLED, false)

        private fun receiving(context: Context) = prefs(context).let {
            it.getBoolean("backgroundNotificationsEnabled", false) || FcmPush.enabled(it)
        }

        private fun barAllowsEdge(context: Context): Boolean {
            val prefs = prefs(context)
            return if (prefs.getBoolean(NotificationBar.MIGRATED, false)) {
                NotificationBar.gate(context, prefs) == null
            } else {
                receiving(context) && NotificationChannels.canShowMessages(context)
            }
        }

        private fun allowed(context: Context) = Build.VERSION.SDK_INT >= 26 &&
            Settings.canDrawOverlays(context) && barAllowsEdge(context) &&
            context.getSystemService(NotificationManager::class.java)
                .getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE

        fun status(context: Context) = mapOf(
            "supported" to (Build.VERSION.SDK_INT >= 26),
            "enabled" to isSelected(context),
            "permission" to Settings.canDrawOverlays(context),
            "running" to (isSelected(context) && allowed(context) && active?.window?.attached == true),
            "huawei" to Build.MANUFACTURER.equals("huawei", ignoreCase = true),
        )

        private fun configureOff(context: Context): Boolean {
            val saved = prefs(context).edit().putBoolean(ENABLED, false).commit()
            context.stopService(Intent(context, MessageEdgeService::class.java))
            return saved
        }

        fun stopIfInactive(context: Context) {
            if (isSelected(context) && !receiving(context)) configureOff(context)
        }

        fun configure(activity: Activity, enabled: Boolean): Boolean {
            if (!enabled) return configureOff(activity)
            if (!allowed(activity) || !activity.hasWindowFocus()) return false
            if (!prefs(activity).edit().putBoolean(ENABLED, true).commit()) return false
            MessageBubble.dismiss(activity)
            return startVisible(activity)
        }

        private fun startVisible(activity: Activity): Boolean {
            if (Build.VERSION.SDK_INT < 26 || activity.isFinishing || activity.isDestroyed) return false
            return runCatching {
                activity.startForegroundService(Intent(activity, MessageEdgeService::class.java)) != null
            }.getOrDefault(false)
        }

        fun onVisible(activity: Activity) {
            if (!isSelected(activity)) return
            if (!allowed(activity)) {
                activity.stopService(Intent(activity, MessageEdgeService::class.java))
            } else if (active == null) {
                startVisible(activity)
            } else {
                active?.window?.clear()
            }
        }

        fun alert() {
            val service = active ?: return
            service.main.post {
                if (active !== service) return@post
                if (!isSelected(service) || !allowed(service)) {
                    service.stopSelf()
                    return@post
                }
                if (!FcmPush.foreground) service.window?.alert()
            }
        }
    }
}
