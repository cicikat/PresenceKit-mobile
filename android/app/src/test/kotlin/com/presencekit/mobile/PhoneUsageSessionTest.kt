package com.presencekit.mobile

import android.content.Context
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.util.UUID
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class PhoneUsageSessionTest {
    private val owner = "a".repeat(64)
    private val second = "b".repeat(64)
    private var now = Instant.parse("2026-12-12T00:00:00Z").toEpochMilli()
    private lateinit var store: UsageStore
    private lateinit var session: PhoneUsageSession
    private val fake = Source()
    private val request = mapOf("scope" to owner, "recent" to true, "history" to true)
    private val config = request + mapOf(
        "enabled" to true, "review" to true, "statistics" to true, "detail" to "category",
    )

    private class Source : UsageSource {
        var allowed = true
        var unlocked = true
        var calls = 0
        var startAt = 0L
        var fail = false
        override fun granted() = allowed
        override fun awake() = unlocked
        override fun forget() {}
        override fun choices() = emptyList<Map<String, String>>()
        override fun rows(start: Long, end: Long, profile: UsageProfile): List<UsageRow>? {
            calls++
            startAt = start
            if (fail) return null
            return listOf(
                UsageRow(start + 1000, UsageKind.RESUME, "private.identifier", "A", UsageTag("games")),
                UsageRow(end - 1000, UsageKind.END, "private.identifier", "A"),
            )
        }
    }

    private fun createSession() = PhoneUsageSession(store, fake, "host", { now }, { ZoneId.of("Asia/Shanghai") })

    @Before
    fun setup() {
        val context: Context = RuntimeEnvironment.getApplication()
        store = UsageStore(File(context.noBackupFilesDir, UUID.randomUUID().toString()))
        session = createSession()
        session.foreground(true)
    }

    private fun sample(args: Map<*, *> = request) = session.call("sample", args)["summary"] as Map<*, *>

    @Test
    fun `active service is isolated to its original scope and rejects expired sampling gaps`() {
        var active = true
        session = PhoneUsageSession(store, fake, "host", { now }, { ZoneId.of("Asia/Shanghai") }) {
            active && it == owner
        }
        session.foreground(true)
        session.call("configure", config)
        session.foreground(false)
        now += 20_000
        assertEquals("games", (sample()["recent"] as Map<*, *>)["category"])
        now += 61_000
        assertEquals("unknown", (sample()["recent"] as Map<*, *>)["status"])
        assertEquals(1, fake.calls)
        session.call("configure", config + ("scope" to second))
        assertEquals("paused", (sample(request + ("scope" to second))["recent"] as Map<*, *>)["status"])
        active = false
        assertEquals("paused", (sample()["recent"] as Map<*, *>)["status"])
        assertEquals(1, fake.calls)
    }

    @Test
    fun `default off permission and lock fail closed`() {
        assertEquals("paused", (sample()["recent"] as Map<*, *>)["status"])
        session.call("configure", config)
        fake.allowed = false
        now += 5_000
        assertEquals("unavailable", (sample()["recent"] as Map<*, *>)["status"])
        fake.allowed = true
        fake.unlocked = false
        assertEquals("screen_off", (sample()["recent"] as Map<*, *>)["status"])
        assertEquals(0, fake.calls)
        fake.unlocked = true
        now += 100_000
        sample()
        now += 5_000
        sample()
        assertEquals(now - 5000L, fake.startAt)
    }

    @Test
    fun `review requires active scope and explicit switch no background sampling`() {
        session.call("configure", config)
        session.foreground(false)
        now += 5_000
        session.foreground(true)
        val summary = sample()
        assertEquals("games", (summary["recent"] as Map<*, *>)["category"])
        assertEquals((now - 1000) / 1000, (summary["recent"] as Map<*, *>)["observed_at"])
        assertEquals(5L, (summary["week"] as Map<*, *>)["interactive_seconds"])
        assertFalse(store.load(owner).encode().contains("private.identifier"))
        session.foreground(false)
        now += 200_000
        assertEquals("paused", (sample()["recent"] as Map<*, *>)["status"])
        assertEquals(1, fake.calls)
        session.foreground(true)
        session.call("configure", config + ("review" to false))
        session.foreground(false)
        now += 15_000
        session.foreground(true)
        assertNull((sample()["recent"] as Map<*, *>)["category"])
        assertEquals(1, fake.calls)
    }

    @Test
    fun `scope switch process death and failed reads cannot bridge gaps`() {
        session.call("configure", config)
        now += 40_000
        session.call("configure", config + ("scope" to second))
        now += 50_000
        assertNull((sample()["recent"] as Map<*, *>)["category"])
        session = createSession()
        session.foreground(true)
        now += 50_000
        sample()
        assertEquals(0, fake.calls)
        fake.fail = true
        now += 20_000
        assertEquals("unavailable", (sample()["recent"] as Map<*, *>)["status"])
        fake.fail = false
        now += 80_000
        sample()
        now += 5_000
        sample()
        assertEquals(now - 5000, fake.startAt)
        assertTrue(store.load(second).book.days.isEmpty())
    }

    @Test
    fun `clear removes aggregates and cursor but retains independent revocation policy`() {
        session.call("configure", config)
        now += 20_000
        sample()
        assertEquals(1, store.load(owner).book.days.size)
        session.call("saveState", request + ("state" to "pending-off"))
        val cleared = session.call("clear", request)
        assertEquals(false, cleared["enabled"])
        assertTrue(store.load(owner).book.days.isEmpty())
        assertEquals("pending-off", session.call("loadState", request)["state"])
        assertNull(session.call("loadState", mapOf("scope" to second))["state"])
        now += 100_000
        session.call("configure", config)
        now += 5_000
        assertEquals(5L, (sample()["month"] as Map<*, *>)["interactive_seconds"])
    }

    @Test
    fun `statistics independent of recent and alias narrowing is irreversible`() {
        session.call("configure", config + ("statistics" to false))
        now += 7_000
        val result = sample()
        assertNull(result["month"])
        assertTrue(store.load(owner).book.days.isEmpty())
        session.call("configure", config)
        now += 7_000
        val history = sample(request + ("recent" to false))
        assertNull(history["recent"])
        assertNotNull(history["week"])
        session.call("configure", config + ("detail" to "total"))
        assertTrue(store.load(owner).book.days.single().totals.isEmpty())
        assertTrue(runCatching { session.call("configure", config + ("aliases" to mapOf(second to "url://bad"))) }.isFailure)
        assertTrue(runCatching { session.call("loadState", mapOf("scope" to "../bad")) }.isFailure)
    }
}
