package com.presencekit.mobile

import android.app.Notification
import android.app.NotificationManager
import android.os.Bundle
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class MessageBubbleTest {
    @Test
    fun `unsupported Android preserves the compatibility receive notification`() {
        val context = RuntimeEnvironment.getApplication()
        assertEquals(
            mapOf("supported" to false, "enabled" to false, "quiet" to false),
            MessageBubble.status(context),
        )
        assertFalse(MessageBubble.configure(context, enabled = true, quiet = false))
        val service = Robolectric.buildService(MobileNotificationService::class.java).create().get()
        NotificationChannels.ensure(service)
        service.deliverBackgroundMessage(null, "visible preview\nprivate body", null, null)
        val manager = context.getSystemService(NotificationManager::class.java)
        val notification = manager.activeNotifications.single { it.id >= 20000 }.notification
        @Suppress("DEPRECATION")
        val messages = notification.extras.getParcelableArray(Notification.EXTRA_MESSAGES)
        assertEquals("visible preview", (messages!!.single() as Bundle).getCharSequence("text"))
        assertNull(notification.shortcutId)
        assertFalse(manager.activeNotifications.any { it.id == MessageBubble.ID })
    }
}
