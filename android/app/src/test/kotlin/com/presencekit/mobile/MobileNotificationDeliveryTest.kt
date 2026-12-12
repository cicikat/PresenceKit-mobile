package com.presencekit.mobile

import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertNotSame
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class MobileNotificationDeliveryTest {
    @Test
    fun `same foreground state and repeated starts do not rewrite notification`() {
        val lifecycle = Robolectric.buildService(MobileNotificationService::class.java).create()
        val service = lifecycle.get()
        val manager = service.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        fun current() = manager.activeNotifications.single { it.id == 10434 }.notification
        try {
            // A promoted notification alone no longer authorizes fallback. Enter
            // the real consent/start path, then hold the poll gate for this UI test.
            val prefs = service.servicePrefs()
            prefs.edit().putString("backendBaseUrl", "https://fixture.invalid")
                .putString("adminToken", "fixture").commit()
            assertEquals(true, NotificationBar.save(prefs, true))
            FcmPush.foreground = true
            assertEquals(Service.START_STICKY, service.onStartCommand(Intent(), 0, 1))
            FcmPush.foreground = false
            service.running = true
            service.pollInFlight = true
            service.activateRelayConsumer()
            service.ensureForeground("waiting")
            service.updateForegroundNotification("connected")
            val connected = current()
            repeat(10) {
                service.markRelayDisconnected()
                service.activatePollingFallbackIfThresholdReached()
                service.updateForegroundNotification("connected")
                service.ensureForeground("waiting")
            }
            assertSame(connected, current())
            // A sustained loss must still show the existing honest fallback state.
            service.relayUnavailableSince = System.currentTimeMillis() - 61_000
            service.activatePollingFallbackIfThresholdReached()
            assertNotSame(connected, current())
            assertEquals(service.getString(R.string.pk_bar_offline), current().extras.getString("android.text"))
            assertEquals(true, service.fallbackPollScheduled)
            service.pauseConsumer(refresh = false)
            assertEquals(false, service.fallbackPollScheduled)
            lifecycle.destroy()
            service.updateForegroundNotification("late worker")
            assertEquals(0, manager.activeNotifications.count { it.id == 10434 })
        } finally {
            FcmPush.foreground = false
            if (MobileNotificationService.isServiceRunning) lifecycle.destroy()
        }
    }

    @Test
    fun `distinct messages notify within thirty minutes and redelivery is deduplicated`() {
        val lifecycle = Robolectric.buildService(MobileNotificationService::class.java).create()
        val service = lifecycle.get()
        val prefs = service.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().clear()
            .putString("backendBaseUrl", "http://127.0.0.1:8080")
            .putString("ownerUserId", "owner")
            .putBoolean("notificationTestMode", false)
            .putLong("lastMessageNotificationAt", System.currentTimeMillis())
            .commit()
        fun deliver(id: String, seq: Long) {
            service.consumeMobileMessage(JSONObject().put("id", id).put("seq", seq)
                .put("content", "message $id").put("timestamp", System.currentTimeMillis() / 1000.0), "poll")
        }
        try {
            deliver("first", 1)
            deliver("second", 2)
            deliver("second", 2)
            val manager = service.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            assertEquals(2, manager.activeNotifications.count { it.id >= 20000 })
            assertEquals(0, prefs.getInt("suppressedMessageNotifications", 0))
        } finally {
            lifecycle.destroy()
        }
    }
}
