package com.presencekit.mobile

import java.io.File
import java.net.InetAddress
import java.net.URL
import java.security.KeyStore
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.TimeUnit
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.KeyManagerFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManagerFactory
import javax.net.ssl.X509TrustManager
import okhttp3.Dns
import okhttp3.OkHttpClient
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.ConscryptMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
@ConscryptMode(ConscryptMode.Mode.OFF)
class RelayLeaseTransportTest {
    @get:Rule val temporary = TemporaryFolder()

    @Test fun addressSelectionIsSingleUseAndRejectsPrivateResults() {
        val host = "relay.example.org"
        val public = InetAddress.getByAddress(byteArrayOf(93, 3, 1, 1))
        val answers = mutableListOf(public)
        var count = 0
        val resolver = object : Dns {
            override fun lookup(hostname: String): List<InetAddress> {
                count++
                return answers
            }
        }
        val approved = RelayAddresses.checked("https://$host", resolver)
        answers.add(InetAddress.getLoopbackAddress())
        repeat(2) { assertEquals(listOf(public), approved.lookup(host)) }
        assertEquals(1, count)
        assertTrue(approved.matches(public))
        assertFalse(approved.matches(InetAddress.getLoopbackAddress()))
        assertTrue(runCatching { approved.lookup("other.example.org") }.isFailure)
        assertTrue(runCatching { RelayAddresses.checked("https://$host", resolver) }.isFailure)
        answers.clear()
        assertTrue(runCatching { RelayAddresses.checked("https://$host", resolver) }.isFailure)
    }

    @Test fun backendProjectionWhenProvided() {
        val file = System.getenv("PK23B_SYNTHETIC_CONTRACT")
        assumeTrue(!file.isNullOrBlank())
        val json = JSONObject(File(file!!).readText().removePrefix("\uFEFF"))
        fun parse(mode: String) = RelayLeaseContract.parse(
            json.getJSONObject(mode).toString(), json.getLong("now"), json.getLong("grantEnd"),
        )
        assertTrue(parse("managed") is RelayLeaseContract.Managed)
        assertSame(RelayLeaseContract.Legacy, parse("legacy"))
        assertSame(RelayLeaseContract.Disabled, parse("disabled"))
    }

    // The certificate and trust store exist only for this loopback fixture. Neither
    // the Android trust policy nor JVM-wide network defaults are touched.
    private lateinit var fixtureTrust: X509TrustManager
    private fun fixtureTLS(): SSLContext {
        val store = File(temporary.root, "lease.p12")
        val suffix = if (File.separatorChar == '\\') ".exe" else ""
        val tool = File(System.getProperty("java.home"), "bin/keytool$suffix")
        val pass = UUID.randomUUID().toString()
        val process = ProcessBuilder(
            tool.absolutePath, "-genkeypair", "-alias", "temporary", "-keyalg", "EC",
            "-keystore", store.absolutePath, "-storetype", "PKCS12", "-validity", "1",
            "-storepass:env", "PK_TLS_TEST_PASS", "-dname", "CN=localhost", "-ext", "SAN=ip:127.0.0.1,dns:relay.example.org",
        ).apply {
            environment()["PK_TLS_TEST_PASS"] = pass
            redirectErrorStream(true)
        }.start()
        assertTrue(process.waitFor(20, TimeUnit.SECONDS))
        assertEquals(0, process.exitValue())
        val p12 = KeyStore.getInstance("PKCS12")
        store.inputStream().use { p12.load(it, pass.toCharArray()) }
        val keys = KeyManagerFactory.getInstance("SunX509", "SunJSSE")
        keys.init(p12, pass.toCharArray())
        val trust = TrustManagerFactory.getInstance("PKIX", "SunJSSE")
        trust.init(p12)
        fixtureTrust = trust.trustManagers.filterIsInstance<X509TrustManager>().single()
        return SSLContext.getInstance("TLS", "SunJSSE").apply { init(keys.keyManagers, trust.trustManagers, null) }
    }

    @Test fun authenticatedTlsBootstrapAndSseUseDifferentCredentialsWithoutFollowingRedirects() {
        val tls = fixtureTLS()
        val topic = "pk-" + "a".repeat(32)
        val requests = CopyOnWriteArrayList<Pair<String, Map<String,String>>>()
        tls.serverSocketFactory.createServerSocket(0, 4, InetAddress.getByName("127.0.0.1")).use { server ->
            server.soTimeout = 9000
            val base = "https://127.0.0.1:${server.localPort}"
            val endpoint = "https://relay.example.org:${server.localPort}"
            val body = """{"mode":"managed","relay":{"base_url":"$endpoint","topic":"$topic","token":"synthetic-subscriber","expires_at":1200}}"""
            val worker = Thread {
                val responses = listOf(
                    Triple("200 OK","application/json",body),
                    Triple("200 OK","text/event-stream","data: {}\n\n"),
                    Triple("302 Found\r\nLocation: $base/forbidden", "application/json", body),
                    Triple("404 Not Found", "application/json", body),
                    Triple("200 OK", "application/json", "x".repeat(4097)),
                )
                for ((status, type, data) in responses) {
                    val socket = runCatching { server.accept() }.getOrNull() ?: return@Thread
                    socket.use {
                        it.soTimeout = 6000
                        val input = it.getInputStream().bufferedReader()
                        val line = input.readLine() ?: return@Thread
                        val headers = generateSequence { input.readLine() }.takeWhile(String::isNotEmpty)
                            .associate { h -> h.substringBefore(":").lowercase() to h.substringAfter(":").trim() }
                        requests.add(line to headers)
                        val output = "HTTP/1.1 $status\r\nContent-Type: $type\r\nContent-Length: ${data.length}\r\nConnection: close\r\n\r\n$data"
                        it.getOutputStream().write(output.toByteArray())
                    }
                }
            }.apply { isDaemon = true; start() }
            fun connect(url: URL): HttpsURLConnection = (url.openConnection() as HttpsURLConnection).apply {
                sslSocketFactory = tls.socketFactory
            }
            fun get() = RelayLeaseContract.fetch(base, "fixture-login", "fixture-session", { true }, ::connect)
            val reply = get()
            assertNotNull(reply)
            val lease = RelayLeaseContract.parse(reply!!, 1000, 1400) as RelayLeaseContract.Managed
            val cfg = MobileNotificationService.RelayConfig(lease.base, lease.topic, lease.secret, 1, true)
            val addresses = RelayAddresses("relay.example.org", listOf(InetAddress.getByName("127.0.0.1")))
            val sse = RelayStreams.managed(cfg, addresses, 4000, { true },
                OkHttpClient.Builder().sslSocketFactory(tls.socketFactory, fixtureTrust))
            try {
                assertEquals(200, sse.responseCode)
                assertEquals("data: {}", sse.inputStream.bufferedReader().use { it.readLine() })
            } finally { sse.disconnect() }
            repeat(3) { assertNull(get()) }
            worker.join(3000)
            assertEquals(5, requests.size)
            requests.forEachIndexed { index, (line, headers) ->
                if (index == 1) {
                    assertTrue(line.startsWith("GET /$topic/sse "))
                    assertEquals("Bearer synthetic-subscriber", headers["authorization"])
                    assertEquals("text/event-stream", headers["accept"])
                    assertFalse(headers.containsKey("x-presence-session"))
                } else {
                    assertTrue(line.startsWith("GET /mobile/relay/config "))
                    assertEquals("Bearer fixture-login", headers["authorization"])
                    assertEquals("fixture-session", headers["x-presence-session"])
                }
            }
        }
    }
}
