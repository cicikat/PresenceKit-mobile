package com.presencekit.mobile

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Looper
import android.os.SystemClock
import org.junit.After
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowSettings
import java.time.Duration

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class MobileLifecycleRegressionTest {
    private val app get() = RuntimeEnvironment.getApplication()
    private val prefs get() = app.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    private val notifications get() = app.getSystemService(NotificationManager::class.java)

    @After fun reset() {
        FcmPush.foreground = false
        ShadowSettings.setCanDrawOverlays(false)
        prefs.edit().clear().commit()
    }

    private fun withSampling(block: (UsageSamplingService, UsageSamplingService.Lease, List<String>) -> Unit) {
        val events = mutableListOf<String>()
        val owner = UsageSamplingService.Lease("scope", { events.add(it) }) { true }
        val life = Robolectric.buildService(UsageSamplingService::class.java).create()
        try {
            assertTrue(UsageSamplingService.start(app, owner))
            life.get().onStartCommand(Intent(UsageSamplingService.START), 0, 1)
            assertTrue(UsageSamplingService.active(owner))
            block(life.get(), owner, events)
        } finally {
            life.destroy()
            UsageSamplingService.stop(app, owner)
        }
        assertEquals(listOf("started", "stopped"), events)
    }

    @Test fun stopTapRevokesBeforeFrameworkDestroy() = withSampling { service, owner, events ->
        val action = notifications.activeNotifications.single { it.id == 26023 }.notification.actions.single()
        service.onStartCommand(shadowOf(action.actionIntent).savedIntent, 0, 2)
        assertTrue(shadowOf(service).isStoppedBySelf)
        app.sendBroadcast(Intent(Intent.ACTION_SCREEN_OFF))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(9))
        assertEquals(listOf("started", "stopped"), events)
        assertFalse(UsageSamplingService.active(owner))
    }

    @Test fun screenTransitionCannotSampleAfterNotificationRevocation() = withSampling { service, owner, events ->
        shadowOf(notifications).setNotificationsEnabled(false)
        app.sendBroadcast(Intent(Intent.ACTION_USER_PRESENT))
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(listOf("started", "stopped"), events)
        assertFalse(UsageSamplingService.active(owner))
        assertTrue(shadowOf(service).isStoppedBySelf)
    }

    private fun migrated() {
        prefs.edit().putString("adminToken", "fixture").putString("backendBaseUrl", "https://fixture.invalid")
            .putBoolean("messageEdgeEnabled", true).commit()
        assertTrue(NotificationBar.save(prefs, true))
        ShadowSettings.setCanDrawOverlays(true)
    }

    @Test fun stickyEdgeRequiresBarChannelAfterMigration() {
        migrated()
        notifications.createNotificationChannel(NotificationChannel(NotificationChannels.SERVICE_ID, "bar", 0))
        assertEquals("channel", NotificationBar.gate(app, prefs))
        val life = Robolectric.buildService(MessageEdgeService::class.java).create()
        try {
            assertEquals(Service.START_NOT_STICKY, life.get().onStartCommand(null, 0, 1))
            assertFalse(MessageEdgeService.status(app).getValue("running"))
            assertTrue(MessageEdgeService.isSelected(app))
        } finally { life.destroy() }
    }

    @Test fun stickyEdgeRequiresLoginAfterMigration() {
        migrated()
        prefs.edit().remove("adminToken").commit()
        assertEquals("credential", NotificationBar.gate(app, prefs))
        val life = Robolectric.buildService(MessageEdgeService::class.java).create()
        try {
            assertEquals(Service.START_NOT_STICKY, life.get().onStartCommand(null, 0, 1))
        } finally { life.destroy() }
    }

    @Test fun migratedEdgeStillWorksWithBothPermissionsAndExplicitChoice() {
        migrated()
        val relay = Robolectric.buildService(MobileNotificationService::class.java).create()
        val life = Robolectric.buildService(MessageEdgeService::class.java).create()
        try {
            FcmPush.foreground = true
            assertEquals(Service.START_STICKY, relay.get().onStartCommand(Intent(), 0, 1))
            assertEquals(Service.START_STICKY, life.get().onStartCommand(null, 0, 1))
            shadowOf(Looper.getMainLooper()).idle()
            assertTrue(MessageEdgeService.status(app).getValue("running"))
            assertTrue(NotificationBar.save(prefs, false))
            MessageEdgeService.alert()
            shadowOf(Looper.getMainLooper()).idle()
            assertTrue(shadowOf(life.get()).isStoppedBySelf)
            assertFalse(MessageEdgeService.status(app).getValue("running"))
        } finally {
            life.destroy()
            relay.destroy()
        }
    }

    private fun withRelay(block: (MobileNotificationService, () -> Long) -> Unit) {
        migrated()
        FcmPush.foreground = true
        val life = Robolectric.buildService(MobileNotificationService::class.java).create()
        val alarms = shadowOf(app.getSystemService(AlarmManager::class.java))
        val service = life.get()
        try {
            assertEquals(Service.START_STICKY, service.onStartCommand(Intent(), 0, 1))
            FcmPush.foreground = false
            service.running = true
            // Hold the safety poll at its single-flight gate: no outbound request.
            service.pollInFlight = true
            service.activateRelayConsumer()
            val next = { alarms.scheduledAlarms.single().triggerAtMs - SystemClock.elapsedRealtime() }
            assertTrue(next() > 890_000L)
            service.markRelayDisconnected()
            service.relayUnavailableSince = System.currentTimeMillis() - service.relayFallbackThresholdMs - 1
            block(service, next)
        } finally {
            service.pauseConsumer(refresh = false)
            service.pollInFlight = false
            life.destroy()
        }
    }

    @Test fun disconnectedRelayReplacesLongSafetyAlarmWithOnePromptPoll() = withRelay { service, next ->
        service.activatePollingFallbackIfThresholdReached()
        assertTrue("fallback delay was ${next()} ms", next() in 0..1_000L)
        service.activatePollingFallbackIfThresholdReached()
        assertTrue(next() in 0..1_000L)
        service.activateRelayConsumer()
        assertTrue(next() > 890_000L)
    }

    @Test fun lateRelayCallbackCannotRearmAfterPause() = withRelay { service, _ ->
        val previous = service.pollGeneration.get()
        fun bar() = notifications.activeNotifications.single { it.id == service.foregroundId }.notification
        val before = bar()
        service.pauseConsumer(refresh = false)
        service.activatePollingFallbackIfThresholdReached()
        service.scheduleSupplementalPoll(900_000L, previous)
        assertSame(before, bar())
        assertFalse(service.fallbackPollScheduled)
        assertTrue(shadowOf(app.getSystemService(AlarmManager::class.java)).scheduledAlarms.isEmpty())
    }

    @Test fun disabledChoiceBlocksLateRelayCallbackBeforeServiceDestroy() = withRelay { service, _ ->
        assertTrue(NotificationBar.save(prefs, false))
        NotificationBar.stop(app, prefs)
        service.activatePollingFallbackIfThresholdReached()
        service.scheduleSupplementalPoll(900_000L)
        assertFalse(service.fallbackPollScheduled)
        assertTrue(shadowOf(app.getSystemService(AlarmManager::class.java)).scheduledAlarms.isEmpty())
    }
}
