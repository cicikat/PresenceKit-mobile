package com.presencekit.mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class NotificationConsentTest {
    @Test
    fun `message channel muted is not reported as notification permission granted`() {
        val context = RuntimeEnvironment.getApplication()
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(
            NotificationChannels.MESSAGE_ID, "Messages", NotificationManager.IMPORTANCE_NONE,
        ))
        assertFalse(NotificationChannels.canShowMessages(context))
    }

    @Test
    fun `muted service channel does not disable message notifications`() {
        val context = RuntimeEnvironment.getApplication()
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(
            NotificationChannels.MESSAGE_ID, "Messages", NotificationManager.IMPORTANCE_HIGH,
        ))
        manager.createNotificationChannel(NotificationChannel(
            NotificationChannels.SERVICE_ID, "Service", NotificationManager.IMPORTANCE_NONE,
        ))
        assertTrue(NotificationChannels.canShowMessages(context))
    }
}
