package com.presencekit.mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

object NotificationChannels {
    const val LEGACY_ID = "yexuan_mobile_channel"
    const val LEGACY_SERVICE_ID = "yexuan_mobile_service"
    const val PREVIOUS_SERVICE_ID = "yexuan_mobile_keepalive"
    const val SERVICE_ID = "presencekit_character_bar"
    const val MESSAGE_ID = "yexuan_mobile_messages"

    private fun permitted(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
        ) return false
        val manager = context.getSystemService(NotificationManager::class.java) ?: return false
        return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()
    }

    fun canShowMessages(context: Context): Boolean {
        if (!permitted(context)) return false
        if (Build.VERSION.SDK_INT < 26) return true
        val manager = context.getSystemService(NotificationManager::class.java)
        return manager.getNotificationChannel(MESSAGE_ID)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun serviceSettingsChannelId(context: Context): String {
        if (Build.VERSION.SDK_INT < 26) return SERVICE_ID
        val manager = context.getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(SERVICE_ID) != null) return SERVICE_ID
        return listOf(PREVIOUS_SERVICE_ID, LEGACY_SERVICE_ID).firstOrNull {
            manager.getNotificationChannel(it)?.importance == NotificationManager.IMPORTANCE_NONE
        } ?: SERVICE_ID
    }

    fun canShowService(context: Context): Boolean {
        if (!permitted(context)) return false
        if (Build.VERSION.SDK_INT < 26) return true
        val manager = context.getSystemService(NotificationManager::class.java)
        val channel = manager.getNotificationChannel(SERVICE_ID) ?: return false
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    @Synchronized
    fun ensure(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(MESSAGE_ID) == null) {
            manager.createNotificationChannel(
                NotificationChannel(MESSAGE_ID, context.getString(R.string.pk_message_channel), NotificationManager.IMPORTANCE_HIGH),
            )
        }
        if (manager.getNotificationChannel(SERVICE_ID) != null || serviceSettingsChannelId(context) != SERVICE_ID) return
        val previous = manager.getNotificationChannel(PREVIOUS_SERVICE_ID)
        val channel = NotificationChannel(
            SERVICE_ID, context.getString(R.string.pk_bar_channel), NotificationManager.IMPORTANCE_LOW,
        ).apply {
            setSound(null, null)
            enableVibration(false)
            enableLights(false)
            setShowBadge(false)
            if (previous != null) lockscreenVisibility = previous.lockscreenVisibility
        }
        manager.createNotificationChannel(channel)
        if (manager.getNotificationChannel(SERVICE_ID) != null) {
            listOf(PREVIOUS_SERVICE_ID, LEGACY_SERVICE_ID).forEach { id ->
                if (manager.getNotificationChannel(id)?.importance?.let { it > NotificationManager.IMPORTANCE_NONE } == true) {
                    manager.deleteNotificationChannel(id)
                }
            }
        }
    }
}
