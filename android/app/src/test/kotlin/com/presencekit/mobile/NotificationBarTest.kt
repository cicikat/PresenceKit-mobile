package com.presencekit.mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import java.net.ServerSocket
import java.net.InetSocketAddress
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class NotificationBarTest {
    private val app get() = RuntimeEnvironment.getApplication()
    private val prefs get() = app.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    private val manager get() = app.getSystemService(NotificationManager::class.java)

    private fun legacy(fcm: Boolean, background: Boolean) {
        prefs.edit().putBoolean("fcmEnabled", fcm).putBoolean(NotificationBar.ENABLED, background)
            .putString("fcmInstallation", "fixture-installation").putLong("fcmGeneration", 42L)
            .putString("relayTopic", "fixture").putString("relayBaseUrl", "https://signal.invalid").commit()
        assertTrue(NotificationBar.migrate(prefs, true))
        assertEquals(fcm || background, prefs.getBoolean(NotificationBar.ENABLED, false))
        assertFalse(FcmPush.enabled(prefs))
        assertEquals("fixture-installation", prefs.getString("fcmInstallation", null))
        assertEquals(42L, prefs.getLong("fcmGeneration", 0))
        assertEquals("fixture", prefs.getString("relayTopic", null))
        assertFalse(prefs.getBoolean("notificationBarFirstPrompt", true))
        assertNull(FcmPush.notifyIfEligible(app, mapOf(
            "type" to "new_message", "message_id" to "fixture",
            "seq" to "1", "installation_id" to "fixture-installation", "generation" to "42",
        )))
        assertEquals(0, manager.activeNotifications.size)
        assertTrue(NotificationBar.save(prefs, false))
        assertTrue(NotificationBar.migrate(prefs, true))
        assertFalse(prefs.getBoolean(NotificationBar.ENABLED, true))
    }

    @Test fun oldFcmOnly() = legacy(true, false)
    @Test fun oldPollingOnly() = legacy(false, true)
    @Test fun bothOnOneReceiver() = legacy(true, true)
    @Test fun bothOffStayOff() = legacy(false, false)

    @Test fun upgradeWithoutExplicitChoiceStaysOff() {
        assertTrue(NotificationBar.migrate(prefs, false))
        assertEquals("off", NotificationBar.gate(app, prefs))
    }

    @Test fun newInstallIsIntentOnlyUntilLoginAndConsent() {
        assertTrue(NotificationBar.migrate(prefs, true))
        assertTrue(prefs.getBoolean("notificationBarFirstPrompt", false))
        val status = NotificationBar.status(app, prefs)
        assertEquals(true, status["selected"])
        assertEquals(false, status["active"])
        assertEquals("credential", status["state"])
    }

    @Test fun failedDiskWriteRollsBackPublishedPreference() {
        NotificationBar.save(prefs, false)
        val failed = object : SharedPreferences by prefs {
            override fun edit(): SharedPreferences.Editor {
                val editor = prefs.edit()
                return object : SharedPreferences.Editor by editor {
                    override fun putBoolean(key: String?, value: Boolean): SharedPreferences.Editor {
                        editor.putBoolean(key, value)
                        return this
                    }
                    override fun commit(): Boolean {
                        editor.apply()
                        return false
                    }
                }
            }
        }
        assertFalse(NotificationBar.save(failed, true))
        assertEquals("off", NotificationBar.gate(app, prefs))
    }

    private fun signedIn() {
        prefs.edit().putString("adminToken", "fixture").putString("backendBaseUrl", "https://fixture.invalid").commit()
        assertTrue(NotificationBar.save(prefs, true))
    }

    @Test fun disabledServiceChannelBlocksLaunchWithoutErasingIntent() {
        signedIn()
        manager.createNotificationChannel(NotificationChannel(NotificationChannels.SERVICE_ID, "bar", 0))
        assertEquals("channel", NotificationBar.gate(app, prefs))
        val life = Robolectric.buildService(MobileNotificationService::class.java).create()
        try {
            assertEquals(Service.START_NOT_STICKY, life.get().onStartCommand(Intent(), 0, 1))
            assertFalse(MobileNotificationService.isServiceRunning)
            assertTrue(prefs.getBoolean(NotificationBar.ENABLED, false))
        } finally { life.destroy() }
    }

    @Test fun foregroundStillHasExactlyOneBarAndNoParallelPoll() {
        signedIn()
        FcmPush.foreground = true
        val life = Robolectric.buildService(MobileNotificationService::class.java).create()
        try {
            assertEquals("stopped", NotificationBar.status(app, prefs)["state"])
            val service = life.get()
            assertEquals(Service.START_STICKY, service.onStartCommand(Intent(), 0, 1))
            assertTrue(service.foregroundStarted)
            assertFalse(service.running)
            assertFalse(service.pollInFlight)
            assertEquals("foregroundPoll", NotificationBar.status(app, prefs)["transport"])
            prefs.edit().putString("relayTopic", "fixture").putString("relayBaseUrl", "https://signal.invalid").commit()
            // A local topic alone is no longer authorization for the current session.
            assertEquals("foregroundPoll", NotificationBar.status(app, prefs)["transport"])
            val scheduled = Intent().putExtra(MobileNotificationService.scheduledOneShotExtra, true)
            assertEquals(Service.START_STICKY, service.onStartCommand(scheduled, 0, 2))
            assertEquals(1, manager.activeNotifications.count { it.id == service.foregroundId })
            assertFalse(service.pollInFlight)
            assertTrue(NotificationBar.save(prefs, false))
            assertEquals(Service.START_NOT_STICKY, service.onStartCommand(scheduled, 0, 3))
            assertFalse(service.foregroundStarted)
            assertFalse(MobileNotificationService.isServiceRunning)
            assertTrue(shadowOf(service).isStoppedBySelf)
            assertEquals(false, NotificationBar.status(app, prefs)["active"])
        } finally {
            life.destroy()
            FcmPush.foreground = false
        }
    }

    @Test fun periodicFallbackActivatesPollsAndAcksOnlyInBackground() {
        val calls = CopyOnWriteArrayList<String>()
        val server = ServerSocket()
        server.bind(InetSocketAddress("127.0.0.1", 0))
        val acked = CountDownLatch(1)
        val worker = Thread {
            repeat(3) {
                val connection = runCatching { server.accept() }.getOrNull() ?: return@Thread
                connection.use { socket ->
                    socket.soTimeout = 3000
                    val input = socket.getInputStream().bufferedReader()
                    val path = input.readLine().split(" ")[1].substringBefore("?")
                    val headers = generateSequence { input.readLine() }.takeWhile { it.isNotEmpty() }
                        .associate { it.substringBefore(":").lowercase() to it.substringAfter(":").trim() }
                    val body = buildString {
                        repeat(headers["content-length"]?.toInt() ?: 0) { append(input.read().toChar()) }
                    }
                    calls.add(if (headers["authorization"] == "Bearer fixture") path else "missing auth")
                    val answer = when (path) {
                        "/mobile/poll" -> """{"ok":true,"active":true,"messages":[{"id":"synthetic","content":"sample","seq":1}]}"""
                        "/mobile/ack" -> """{"ok":true}"""
                        else -> """{"ok":true,"active":true}"""
                    }
                    val reply = "HTTP/1.1 200 OK\r\nContent-Length: ${answer.length}\r\nConnection: close\r\n\r\n$answer"
                    socket.getOutputStream().write(reply.toByteArray())
                    if (path == "/mobile/ack" && body == """{"ack_seq":1}""") acked.countDown()
                }
            }
        }.apply { isDaemon = true; start() }
        signedIn()
        prefs.edit().putString("backendBaseUrl", "http://127.0.0.1:${server.localPort}")
            .putString("ownerUserId", "fixture").commit()
        val life = Robolectric.buildService(MobileNotificationService::class.java).create()
        try {
            val service = life.get()
            FcmPush.foreground = true
            service.onStartCommand(Intent(), 0, 1)
            assertTrue(calls.isEmpty())
            FcmPush.foreground = false
            service.background()
            val received = acked.await(5, TimeUnit.SECONDS)
            assertTrue("fixture calls: $calls; error=${prefs.getString("lastBackgroundError", null)}", received)
            for (i in 0..100) {
                if (service.fallbackPollScheduled) break
                Thread.sleep(10)
            }
            assertEquals(listOf("/mobile/activate", "/mobile/poll", "/mobile/ack"), calls.toList())
            assertTrue(service.fallbackPollScheduled)
            assertTrue(service.foregroundStarted)
            assertEquals(1, manager.activeNotifications.count { it.id >= 20000 })
            assertEquals(1L, MobileDeliveryStateStore.of(prefs).lastAckedSeq())
            FcmPush.foreground = true
            service.pauseConsumer()
            assertFalse(service.fallbackPollScheduled)
            assertTrue(service.foregroundStarted)
            NotificationBar.save(prefs, false)
            NotificationBar.stop(app, prefs)
            assertFalse(MobileNotificationService.isServiceRunning)
            FcmPush.foreground = false
            service.background()
            assertEquals(3, calls.size)
        } finally {
            FcmPush.foreground = false
            life.destroy()
            server.close()
            worker.join(1000)
        }
    }
}
