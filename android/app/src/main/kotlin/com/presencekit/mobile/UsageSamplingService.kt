package com.presencekit.mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

/** One visible, non-restarting session. Never stores credentials or starts an Activity. */
class UsageSamplingService : Service() {
    internal class Lease(
        val scope: String,
        val event: (String) -> Unit,
        val allowed: () -> Boolean,
    )

    private val main = Handler(Looper.getMainLooper())
    private var current: Lease? = null
    private val lockEvents = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            tickIfVisible()
        }
    }

    override fun onCreate() {
        super.onCreate()
        val filter = IntentFilter(Intent.ACTION_SCREEN_OFF).apply { addAction(Intent.ACTION_USER_PRESENT) }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(lockEvents, filter, RECEIVER_NOT_EXPORTED)
        else registerReceiver(lockEvents, filter)
    }
    private val tick = object : Runnable {
        override fun run() {
            if (tickIfVisible()) main.postDelayed(this, 20_000)
        }
    }

    private fun tickIfVisible(): Boolean {
        val owner = current ?: return false
        if (!active(owner) || !owner.allowed() || !visible(this)) {
            finishSession()
            stopSelf()
            return false
        }
        owner.event("tick")
        return active(owner)
    }

    // stopSelf is asynchronous. Retire the lease before another broadcast or timer can tick.
    private fun finishSession() {
        main.removeCallbacks(tick)
        val owner = current ?: return
        current = null
        if (running === owner) running = null
        if (lease === owner) {
            lease = null
            owner.event("stopped")
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val request = lease
        if (request == null || intent?.action != START || !request.allowed()) {
            if (request != null && current == null) current = request
            finishSession()
            stopSelf()
            return START_NOT_STICKY
        }
        current = request
        runCatching {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.usage_sampling), NotificationManager.IMPORTANCE_LOW),
            )
            check(visible(this))
            val stop = PendingIntent.getService(
                this, ID, Intent(this, UsageSamplingService::class.java).setAction(STOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val notification = Notification.Builder(this, CHANNEL)
                .setContentTitle(getString(R.string.usage_sampling))
                .setContentText(getString(R.string.usage_sampling_text))
                .setSmallIcon(android.R.drawable.ic_menu_recent_history)
                .setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false)
                .addAction(Notification.Action.Builder(null, getString(R.string.usage_sampling_stop), stop).build())
                .build()
            startForeground(ID, notification)
            running = request
            request.event("started")
            main.removeCallbacks(tick)
            main.postDelayed(tick, 8_000)
        }.onFailure {
            finishSession()
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        unregisterReceiver(lockEvents)
        finishSession()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val ID = 26023
        private const val CHANNEL = "pk_app_usage"
        internal const val START = "com.presencekit.mobile.USAGE_START"
        internal const val STOP = "com.presencekit.mobile.USAGE_STOP"
        @Volatile private var lease: Lease? = null
        @Volatile private var running: Lease? = null

        internal fun visible(context: Context): Boolean {
            val nm = context.getSystemService(NotificationManager::class.java)
            return nm.areNotificationsEnabled() && nm.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
        }

        internal fun active(owner: Lease?): Boolean = owner != null && owner === lease && owner === running

        internal fun start(context: Context, request: Lease): Boolean {
            if (lease != null || !visible(context) || !request.allowed()) return false
            lease = request
            return runCatching {
                requireNotNull(context.startForegroundService(Intent(context, UsageSamplingService::class.java).setAction(START)))
                true
            }.getOrElse { lease = null; false }
        }

        internal fun stop(context: Context, owner: Lease?) {
            if (owner == null || lease !== owner) return
            lease = null
            running = null
            context.stopService(Intent(context, UsageSamplingService::class.java))
        }
    }
}
