package com.presencekit.mobile

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.provider.Settings

/** One system-controlled inbox bubble, with no role or message data in its shortcut. */
internal object MessageBubble {
    private const val ENABLED = "systemMessageBubbleEnabled"
    private const val QUIET = "systemMessageBubbleQuiet"
    internal const val ID = 26000
    private const val SHORTCUT = "presencekit-inbox-bubble"
    private fun prefs(context: Context) =
        context.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)

    fun status(context: Context): Map<String, Boolean> {
        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        val prefs = prefs(context)
        return mapOf(
            "supported" to supported,
            "enabled" to (supported && prefs.getBoolean(ENABLED, false)),
            "quiet" to prefs.getBoolean(QUIET, false),
        )
    }

    @Synchronized
    fun configure(context: Context, enabled: Boolean, quiet: Boolean): Boolean {
        if (enabled && Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        if (!prefs(context).edit().putBoolean(ENABLED, enabled).putBoolean(QUIET, quiet).commit()) return false
        if (!enabled) {
            dismiss(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) runCatching {
                val shortcuts = context.getSystemService(ShortcutManager::class.java)
                shortcuts.removeDynamicShortcuts(listOf(SHORTCUT))
                shortcuts.removeLongLivedShortcuts(listOf(SHORTCUT))
            }
        }
        return true
    }

    @Synchronized
    fun dismiss(context: Context) {
        context.getSystemService(NotificationManager::class.java)?.cancel(ID)
    }

    @Synchronized
    fun post(context: Context, openMain: PendingIntent): Boolean {
        val prefs = prefs(context)
        if (MessageEdgeService.isSelected(context) || Build.VERSION.SDK_INT < Build.VERSION_CODES.R ||
            !prefs.getBoolean(ENABLED, false) || !NotificationChannels.canShowMessages(context) ||
            (!FcmPush.enabled(prefs) && !prefs.getBoolean("backgroundNotificationsEnabled", false))
        ) return false
        return runCatching {
            val manager = context.getSystemService(NotificationManager::class.java)
            // Submit as a normal conversation notification too, so Android can offer
            // the user's first per-conversation opt-in from its own notification UI.
            val shortcuts = context.getSystemService(ShortcutManager::class.java)
            val label = context.getString(R.string.app_name)
            val icon = Icon.createWithResource(context, R.mipmap.ic_launcher)
            val person = Person.Builder().setName(label).setKey(SHORTCUT).setIcon(icon).build()
            val target = Intent(context, MessageBubbleActivity::class.java).setAction(Intent.ACTION_VIEW)
            if (shortcuts.dynamicShortcuts.none { it.id == SHORTCUT } &&
                !shortcuts.addDynamicShortcuts(listOf(ShortcutInfo.Builder(context, SHORTCUT)
                    .setShortLabel(label).setIntent(target).setIcon(icon)
                    .setPerson(person).setLongLived(true).build()))
            ) return false

            val openBubble = PendingIntent.getActivity(
                context, 260, target,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
            )
            val generic = context.getString(R.string.fcm_new_message)
            val publicVersion = Notification.Builder(context, NotificationChannels.MESSAGE_ID)
                .setSmallIcon(android.R.drawable.ic_dialog_email)
                .setContentTitle(label).setContentText(generic).build()
            val reducedMotion = Settings.Global.getFloat(
                context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f,
            ) == 0f
            val bubble = Notification.BubbleMetadata.Builder(openBubble, icon)
                .setDesiredHeight(320).build()
            val notification = Notification.Builder(context, NotificationChannels.MESSAGE_ID)
                .setSmallIcon(android.R.drawable.ic_dialog_email)
                .setContentTitle(label).setContentText(generic)
                .setStyle(Notification.MessagingStyle(Person.Builder().setName(label).build())
                    .addMessage(generic, System.currentTimeMillis(), person))
                .setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(publicVersion)
                .setShortcutId(SHORTCUT).setBubbleMetadata(bubble).setContentIntent(openMain)
                .setOnlyAlertOnce(reducedMotion || prefs.getBoolean(QUIET, false))
                .build()
            manager.notify(ID, notification)
            true
        }.getOrDefault(false)
    }
}
