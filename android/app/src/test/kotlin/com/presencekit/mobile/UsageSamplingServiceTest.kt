package com.presencekit.mobile

import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Looper
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.time.Duration

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class UsageSamplingServiceTest {
    private val context: Context = RuntimeEnvironment.getApplication()

    @Test
    fun `only a live explicit session can run with an ongoing notification and working stop`() {
        val events = mutableListOf<String>()
        val owner = UsageSamplingService.Lease("fixture", { events.add(it) }) { true }
        val other = UsageSamplingService.Lease("other", {}) { false }
        val start = Intent(context, UsageSamplingService::class.java).setAction(UsageSamplingService.START)
        val controller = Robolectric.buildService(UsageSamplingService::class.java).create()
        val service = controller.get()
        try {
            assertFalse(UsageSamplingService.start(context, other))
            assertTrue(UsageSamplingService.start(context, owner))
            assertFalse(UsageSamplingService.active(owner))
            assertEquals(Service.START_NOT_STICKY, service.onStartCommand(start, 0, 1))
            assertTrue(UsageSamplingService.active(owner))
            val nm = context.getSystemService(NotificationManager::class.java)
            val notification = nm.activeNotifications.single { it.id == 26023 }.notification
            assertNull(notification.fullScreenIntent)
            assertNull(notification.contentIntent)
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(9))
            assertEquals(listOf("started","tick"),events)
            val stop = shadowOf(notification.actions.single().actionIntent).savedIntent
            assertEquals(UsageSamplingService.STOP, stop.action)
            assertEquals(Service.START_NOT_STICKY, service.onStartCommand(stop, 0, 2))
        } finally {
            controller.destroy()
            UsageSamplingService.stop(context, owner)
        }
        assertEquals("stopped", events.last())
        assertFalse(UsageSamplingService.active(owner))
        val after = Robolectric.buildService(UsageSamplingService::class.java).create()
        assertEquals(Service.START_NOT_STICKY, after.get().onStartCommand(start, 0, 3))
        assertFalse(UsageSamplingService.active(owner))
        after.destroy()
    }
}
