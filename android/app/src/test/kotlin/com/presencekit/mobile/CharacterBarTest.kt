package com.presencekit.mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.graphics.Bitmap
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28], qualifiers = "zh-rCN")
class CharacterBarTest {
    private val app get() = RuntimeEnvironment.getApplication()
    private val manager get() = app.getSystemService(NotificationManager::class.java)
    private val prefs get() = app.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)

    private fun channel(id: String, importance: Int) {
        manager.createNotificationChannel(NotificationChannel(id, "Previous", importance))
    }

    @Test
    fun lowSilentServiceMigrationKeepsMessageSettings() {
        channel(NotificationChannels.PREVIOUS_SERVICE_ID, NotificationManager.IMPORTANCE_MIN)
        channel(NotificationChannels.MESSAGE_ID, NotificationManager.IMPORTANCE_NONE)
        prefs.edit().putInt("notificationChannelVersion", 6).commit()
        repeat(2) { NotificationChannels.ensure(app) }
        val bar = manager.getNotificationChannel(NotificationChannels.SERVICE_ID)
        assertEquals(NotificationManager.IMPORTANCE_LOW, bar.importance)
        assertNull(bar.sound)
        assertFalse(bar.shouldVibrate())
        assertFalse(bar.canShowBadge())
        assertTrue(NotificationChannels.canShowService(app))
        assertFalse(NotificationChannels.canShowMessages(app))
        assertEquals("Previous", manager.getNotificationChannel(NotificationChannels.MESSAGE_ID).name)
        assertNull(manager.getNotificationChannel(NotificationChannels.PREVIOUS_SERVICE_ID))
    }

    @Test
    fun mutedOldServiceDoesNotGetAReplacement() {
        channel(NotificationChannels.PREVIOUS_SERVICE_ID, NotificationManager.IMPORTANCE_NONE)
        repeat(2) { NotificationChannels.ensure(app) }
        assertEquals(NotificationChannels.PREVIOUS_SERVICE_ID, NotificationChannels.serviceSettingsChannelId(app))
        assertFalse(NotificationChannels.canShowService(app))
        assertNull(manager.getNotificationChannel(NotificationChannels.SERVICE_ID))
        assertTrue(NotificationChannels.canShowMessages(app))
    }

    @Test
    fun mutedNewBarStaysMuted() {
        channel(NotificationChannels.SERVICE_ID, NotificationManager.IMPORTANCE_NONE)
        NotificationChannels.ensure(app)
        assertFalse(NotificationChannels.canShowService(app))
        assertTrue(NotificationChannels.canShowMessages(app))
        assertEquals(NotificationChannels.SERVICE_ID, NotificationChannels.serviceSettingsChannelId(app))
    }

    @Test
    fun sameStatusRefreshesRoleAndAvatarWithoutUnscopedLeakage() {
        val lifecycle = Robolectric.buildService(MobileNotificationService::class.java).create()
        val service = lifecycle.get()
        val scope = "https://example.org|owner"
        val session = "sessionCharacterId.$scope"
        prefs.edit().putString("backendBaseUrl", "https://example.org/")
            .putString("ownerUserId", "owner")
            .putString(session, "rose")
            .putString("profileDisplayName.rose", "玫瑰")
            .putString("cachedCharacterDisplayName.$scope|sky", "星空")
            .putString("cachedCharacterDisplayName", "Unscoped")
            .commit()
        fun current() = manager.activeNotifications.single { it.id == service.foregroundId }.notification
        val avatar = File(service.filesDir, "profile_avatar_rose.png")
        avatar.outputStream().use { Bitmap.createBitmap(24, 24, Bitmap.Config.ARGB_8888).compress(Bitmap.CompressFormat.PNG, 100, it) }
        try {
            service.ensureForeground("connecting")
            val first = current()
            assertEquals("玫瑰", first.extras.getString(Notification.EXTRA_TITLE))
            assertEquals("连接中", first.extras.getString(Notification.EXTRA_TEXT))
            assertEquals(R.drawable.ic_pk_status, first.smallIcon.resId)
            assertNotNull(first.getLargeIcon())
            assertEquals(NotificationChannels.SERVICE_ID, first.channelId)
            assertTrue(first.flags and Notification.FLAG_ONGOING_EVENT != 0)
            assertTrue(first.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)
            assertEquals(MobileNotificationService.openLatestMessageAction, shadowOf(first.contentIntent).savedIntent.action)
            service.updateForegroundNotification("online")
            val online = current()
            assertEquals("在这里", online.extras.getString(Notification.EXTRA_TEXT))
            service.updateForegroundNotification("online")
            assertSame(online, current())
            prefs.edit().putString(session, "sky").commit()
            service.updateForegroundNotification("online")
            assertEquals("星空", current().extras.getString(Notification.EXTRA_TITLE))
            assertNull(current().getLargeIcon())
            prefs.edit().putString(session, "cloud").commit()
            service.updateForegroundNotification("offline")
            assertEquals("TA", current().extras.getString(Notification.EXTRA_TITLE))
            assertEquals("暂时联系不上", current().extras.getString(Notification.EXTRA_TEXT))
            avatar.copyTo(File(service.filesDir, "profile_avatar.png"), overwrite = true)
            prefs.edit().remove(session).putString("profileDisplayName", "Unscoped").commit()
            service.updateForegroundNotification("offline")
            assertEquals("TA", current().extras.getString(Notification.EXTRA_TITLE))
            assertNull(current().getLargeIcon())
            service.updateForegroundNotification("untrusted engineering details")
            assertEquals("连接中", current().extras.getString(Notification.EXTRA_TEXT))
        } finally {
            lifecycle.destroy()
        }
    }
}
