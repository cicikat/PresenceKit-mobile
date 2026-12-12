package com.presencekit.mobile

import android.app.Activity
import android.app.AppOpsManager
import android.os.Looper
import android.os.Process
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.StandardMethodCodec
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicReference
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class PhoneUsageBridgeTest {
    private class Bus : BinaryMessenger {
        var listener: BinaryMessenger.BinaryMessageHandler? = null
        override fun send(channel: String, message: ByteBuffer?) = error("no out-of-band sends")
        override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) =
            error("no out-of-band sends")

        override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) {
            assertEquals("presencekit/phone_usage", channel)
            listener = handler
        }

        fun call(method: String, extra: Map<String, Any> = emptyMap()): Map<*, *> {
            val codec = StandardMethodCodec.INSTANCE
            val result = AtomicReference<ByteBuffer>()
            val data = codec.encodeMethodCall(MethodCall(method, mapOf("scope" to "e".repeat(64)) + extra))
            data.flip()
            requireNotNull(listener).onMessage(data) { result.set(it) }
            val deadline = System.nanoTime() + 5_000_000_000L
            while (result.get() == null && System.nanoTime() < deadline) {
                shadowOf(Looper.getMainLooper()).idle()
                Thread.sleep(5)
            }
            val envelope = requireNotNull(result.get())
            envelope.flip()
            return codec.decodeEnvelope(envelope) as Map<*, *>
        }
    }

    @Test
    fun `Flutter standard codec settings scope pause revoke and clear reach native session`() {
        val host = Robolectric.buildActivity(Activity::class.java).setup()
        val activity = host.get()
        val ops = shadowOf(activity.getSystemService(AppOpsManager::class.java))
        ops.setMode(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), activity.packageName, AppOpsManager.MODE_ALLOWED)
        val bus = Bus()
        val bridge = PhoneUsageBridge(activity, bus)
        try {
            bridge.foreground(true)
            assertEquals(false, bus.call("clear")["enabled"])
            assertEquals(true, bus.call("status")["continuous_supported"])
            assertEquals(false, bus.call("status")["continuous_running"])
            assertEquals(false, bus.call("startMonitoring")["started"])
            val config = mapOf("enabled" to true, "statistics" to true, "review" to false, "detail" to "category")
            assertEquals(true, bus.call("configure", config)["enabled"])
            val summary = bus.call("sample", mapOf("recent" to true, "history" to true))["summary"] as Map<*, *>
            assertEquals(setOf("recent", "week", "month"), summary.keys)
            bridge.foreground(false)
            val paused = bus.call("sample", mapOf("recent" to true))["summary"] as Map<*, *>
            assertEquals("paused", (paused["recent"] as Map<*, *>)["status"])
            bus.call("saveState", mapOf("state" to "deny"))
            bus.call("clear")
            assertEquals("deny", bus.call("loadState")["state"])
            assertEquals(false, bus.call("status")["enabled"])
        } finally {
            bridge.dispose()
            assertNull(bus.listener)
            host.pause().stop().destroy()
        }
    }
}
