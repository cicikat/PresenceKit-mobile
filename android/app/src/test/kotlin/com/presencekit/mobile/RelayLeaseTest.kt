package com.presencekit.mobile

import android.content.Context
import java.net.InetAddress
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class RelayLeaseTest {
    private val app get() = RuntimeEnvironment.getApplication()
    private val prefs get() = app.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    private class Secrets : SecureCredentialStorage {
        var fail = false
        val records = mutableMapOf<String, String>()
        override fun read(key: String) = records[key]
        override fun write(key: String, value: String): Boolean {
            if (!fail) records[key] = value
            return !fail
        }
        override fun delete(key: String): Boolean { records.remove(key); return true }
    }
    private val store = Secrets()
    private var wall = 1000L
    private var elapsed = 1000L
    private val book by lazy { RelayLeaseBook(store, prefs, { wall }, { elapsed }) }
    private val a = RelayBinding("https://alpha.example.org", "owner", "a", "fixture-a", "dev")
    private val b = RelayBinding("https://bravo.example.org", "friend", "b", "fixture-b", "dev")
    private val legacy = """{"mode":"legacy","relay":null}"""
    private val disabled = """{"relay":null,"mode":"disabled"}"""
    private val topic = "pk-" + "f".repeat(32)
    private val secret = "subscriber-not-a-real-secret"
    private val example = """{"relay":{"topic":"$topic","base_url":"https://relay.example.org:443","token":"$secret","expires_at":1100},"mode":"managed"}"""
    private fun manual() = MobileNotificationService.RelayConfig("https://original.example.org", "original", "manual")
    private fun load() {
        prefs.edit().putString("relayBaseUrl", "https://original.example.org").putString("relayTopic", "original")
            .putString("relayToken", "synthetic-legacy").commit()
        book.pinManual(a)
    }

    @Test fun strictEnvelopeAndExpiry() {
        val ok = RelayLeaseContract.parse(example, wall, 1100) as RelayLeaseContract.Managed
        assertEquals("https://relay.example.org", ok.base)
        assertEquals(secret, ok.secret)
        assertFalse(ok.toString().contains(secret))
        for (bad in listOf(
            "{}", """{"relay":null}""", disabled.replace("disabled", "future"), legacy.replace("legacy", "managed"),
            example.replace("managed", "legacy"), example.replace("1100", "1000"), example.replace("1100", "87401"),
            example.replace("1100", "1099.5"), example.replace("1100", "\"1100\""),
            example.replace(topic, "bad"), example.replace(secret, "invalid"), example.replace(secret, "x".repeat(513)),
            example.replace(secret, "secret-contains-space invalid"), example.replace("https:", "http:"),
            example.replace("\"relay\":", "\"relay\":null,\"relay\":"), example.replace("\"token\":", "\"x\":1,\"token\":"),
            example + "{}", example.dropLast(1),
        )) assertNull(RelayLeaseContract.parse(bad, wall, 100000))
        assertNull(RelayLeaseContract.parse(example, wall, 1099))
    }

    @Test fun strictOriginsNoAuthorityTricksOrPrivateDestinations() {
        for (bad in listOf(
            "http://relay.example.org", "https://user@relay.example.org", "https://relay.example.org/sse",
            "https://relay.example.org?x", "https://relay.example.org#", "https://relay.example.org/",
            "https://relay.example.org:0", "https://relay.example.org:65536", "https://relay.example.org.",
            "https://localhost", "https://relay.local", "https://127.0.0.1", "https://[::1]", "https://100.64.0.2",
        )) assertNull(RelayLeaseContract.publicOrigin(bad))
        assertEquals("https://relay.example.org:8888", RelayLeaseContract.publicOrigin("https://relay.example.org:8888"))
        for (address in listOf("127.0.0.1", "169.254.169.254", "192.168.1.1", "100.64.0.2", "10.1.1.1", "::1", "fc00::1")) {
            assertFalse(RelayLeaseContract.publicAddress(InetAddress.getByName(address)))
        }
        assertNull(RelayLeaseContract.fetch("http://alpha.example.org", "test", "session", { true }) {
            fail("must not open"); throw AssertionError()
        })
    }

    @Test fun managedWinsLateResponsesAndOtherIdentitiesCannotAccess() {
        load()
        val idA = book.begin(a, "session-a")!!
        val idB = book.begin(b, "session-b")!!
        assertNull(book.complete(idA, example, 1300))
        assertNotNull(book.complete(idB, example, 1300))
        assertNull(book.route(a, ::manual))
        for (other in listOf(
            RelayBinding(b.origin, b.owner, "new-role", b.credential, "dev"),
            RelayBinding(b.origin, b.owner, b.character, "rotated", "dev"),
            RelayBinding(b.origin, "other", b.character, b.credential, "dev"),
            RelayBinding(b.origin, b.owner, b.character, b.credential, "release"),
            RelayBinding(a.origin, b.owner, b.character, b.credential, "dev"),
        )) assertNull(book.route(other, ::manual))
        val config = book.route(b, ::manual)!!
        assertTrue(config.managed)
        assertEquals(secret, config.token)
        assertFalse(config.toString().contains(secret))
        assertEquals(1, store.records.size)
        assertFalse(prefs.all.toString().contains(secret))
        assertFalse(prefs.all.toString().contains(topic))
        assertFalse(prefs.all.toString().contains("session-b"))
        book.clear()
        assertTrue(store.records.isEmpty())
        assertNull(book.complete(idB, example, 1300))
        assertFalse(book.valid(idB))
    }

    @Test fun explicitLegacyOnlyAndNoCrossInstanceManualReuse() {
        load()
        var sequence = 0
        fun receive(body: String?, binding: RelayBinding = a) {
            val id = book.begin(binding, "grant-${sequence++}")!!
            book.complete(id, body, 1300)
        }
        receive(legacy)
        assertEquals("original", book.route(a, ::manual)?.topic)
        assertNull(book.route(a) { MobileNotificationService.RelayConfig("http://localhost", "test", "secret") })
        receive(legacy, b)
        assertNull(book.route(b, ::manual))
        for (body in listOf(disabled, null, "bad", """{"relay":null}""")) {
            receive(example)
            assertEquals(secret, book.route(a, ::manual)?.token)
            receive(body)
            assertNull(book.route(a, ::manual))
            assertEquals("original", prefs.getString("relayTopic", null))
            assertEquals("synthetic-legacy", prefs.getString("relayToken", null))
            assertTrue(store.records.isEmpty())
        }
    }

    @Test fun noLegacyOrNoKeystoreMeansPoll() {
        val id = book.begin(a, "grant")!!
        assertNull(book.complete(id, legacy, 1300))
        assertNull(book.route(a, ::manual))
        store.fail = true
        assertNull(book.complete(book.begin(a, "new")!!, example, 1300))
        assertNull(book.route(a, ::manual))
        assertFalse(prefs.all.toString().contains(secret))
    }

    @Test fun throttledSingleFlightExpiryAndReauthentication() {
        val id = book.begin(a, "grant")!!
        assertNull(book.begin(a, "grant"))
        book.complete(id, example, 1200)
        assertNull(book.begin(a, "grant"))
        elapsed += 100000
        assertNull(book.route(a, ::manual))
        assertFalse(book.valid(id))
        val next = book.begin(a, "grant")!!
        book.complete(next, example, 1200)
        wall = 1100
        assertNull(book.route(a, ::manual))
        assertFalse(book.valid(next))
        assertNotNull(book.begin(a, "reauth"))
        val freshProcess = RelayLeaseBook(store, prefs, { wall }, { elapsed })
        assertNull(freshProcess.route(a, ::manual))
        assertTrue(store.records.isEmpty())
    }
}
