package com.presencekit.mobile

import android.util.JsonReader
import android.util.JsonToken
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.StringReader
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.URI
import java.net.URL
import java.nio.ByteBuffer
import java.nio.charset.StandardCharsets
import javax.net.ssl.HttpsURLConnection

/** No exceptions or DTO stringification may include a URL, access token or grant. */
internal object RelayLeaseContract {
    private const val MAX_BYTES = 4096
    private val topic = Regex("pk-[0-9a-f]{32}")
    private val token = Regex("[A-Za-z0-9._~+/=-]{16,512}")
    private val label = Regex("[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?")
    private val blocked = setOf("local", "localhost", "internal", "invalid", "test", "example", "home", "lan", "onion", "arpa")
    private val origin = Regex("https://[a-zA-Z0-9.-]+(?::[0-9]{1,5})?")

    sealed interface Decision
    object Legacy : Decision
    object Disabled : Decision
    class Managed(val base: String, val topic: String, val secret: String, val expires: Long) : Decision

    fun publicOrigin(raw: String): String? {
        if (!origin.matches(raw)) return null
        val uri = runCatching { URI(raw) }.getOrNull() ?: return null
        val host = uri.host?.lowercase() ?: return null
        val parts = host.split('.')
        if (host.length > 253 || parts.size < 2 || !parts.all { label.matches(it) } ||
            parts.last() in blocked || parts.last().none { it in 'a'..'z' } ||
            uri.port != -1 && uri.port !in 1..65535
        ) return null
        return BackendSecurityPolicy.originFor(raw)
    }

    fun publicAddress(address: InetAddress): Boolean {
        if (address.isAnyLocalAddress || address.isLoopbackAddress || address.isLinkLocalAddress ||
            address.isSiteLocalAddress || address.isMulticastAddress) return false
        val bytes = address.address.map { it.toInt() and 255 }
        if (bytes.size == 16) return bytes[0] in 0x20..0x3f &&
            !(bytes[0] == 0x20 && bytes[1] == 1 && bytes[2] == 0xd && bytes[3] == 0xb8)
        if (bytes.size != 4) return false
        val (a, b, c) = bytes
        return a in 1..223 && !(a == 100 && b in 64..127) &&
            !(a == 192 && b == 0 && c in listOf(0, 2)) &&
            !(a == 198 && (b in 18..19 || b == 51 && c == 100)) &&
            !(a == 203 && b == 0 && c == 113)
    }

    fun publicDestination(base: String): Boolean {
        val host = URI(publicOrigin(base) ?: return false).host
        val addresses = InetAddress.getAllByName(host)
        return addresses.isNotEmpty() && addresses.all(::publicAddress)
    }

    private fun JsonReader.text(): String {
        require(peek() == JsonToken.STRING)
        return nextString()
    }

    private fun JsonReader.managed(now: Long, grantEnd: Long): Managed {
        val fields = mutableSetOf<String>()
        var base = ""
        var topic = ""
        var secret = ""
        var expiry = 0L
        beginObject()
        while (hasNext()) {
            val name = nextName()
            require(fields.add(name))
            when (name) {
                "base_url" -> base = requireNotNull(publicOrigin(text()))
                "topic" -> topic = text()
                "token" -> secret = text()
                "expires_at" -> {
                    require(peek() == JsonToken.NUMBER)
                    val raw = nextString()
                    require(raw.all { it in '0'..'9' })
                    expiry = raw.toLong()
                }
                else -> error("unexpected relay field")
            }
        }
        endObject()
        require(fields.size == 4 && RelayLeaseContract.topic.matches(topic) && token.matches(secret))
        require(expiry > now && expiry <= now + 86400 && expiry <= grantEnd)
        return Managed(base, topic, secret, expiry)
    }

    fun parse(body: String, now: Long, grantEnd: Long): Decision? = runCatching {
        require(body.length <= MAX_BYTES && now < grantEnd)
        JsonReader(StringReader(body)).use { json ->
            var mode = ""
            var lease: Managed? = null
            val fields = mutableSetOf<String>()
            json.beginObject()
            while (json.hasNext()) {
                val name = json.nextName()
                require(fields.add(name))
                when (name) {
                    "mode" -> mode = json.text()
                    "relay" -> if (json.peek() == JsonToken.NULL) json.nextNull() else lease = json.managed(now, grantEnd)
                    else -> error("unexpected envelope")
                }
            }
            json.endObject()
            require(fields.size == 2 && json.peek() == JsonToken.END_DOCUMENT)
            when {
                mode == "legacy" && lease == null -> Legacy
                mode == "disabled" && lease == null -> Disabled
                mode == "managed" -> lease
                else -> null
            }
        }
    }.getOrNull()

    fun subscription(
        config: MobileNotificationService.RelayConfig,
        readTimeoutMs: Int,
        open: (URL) -> HttpURLConnection = { it.openConnection() as HttpURLConnection },
    ): HttpURLConnection {
        if (config.managed) {
            require(publicOrigin(config.baseUrl) == config.baseUrl && topic.matches(config.topic))
            require(token.matches(config.token.orEmpty()))
        }
        require(config.token == null || config.baseUrl.startsWith("https://"))
        return open(URL("${config.baseUrl}/${config.topic}/sse")).apply {
            requestMethod = "GET"
            instanceFollowRedirects = false
            useCaches = false
            connectTimeout = 8000
            readTimeout = readTimeoutMs
            setRequestProperty("Accept", "text/event-stream")
            setRequestProperty("Cache-Control", "no-cache")
            config.token?.let { setRequestProperty("Authorization", "Bearer $it") }
        }
    }

    fun fetch(
        base: String,
        credential: String,
        session: String,
        current: () -> Boolean,
        open: (URL) -> HttpsURLConnection = { it.openConnection() as HttpsURLConnection },
    ): String? = runCatching {
        require(base.startsWith("https://") && BackendSecurityPolicy.originFor(base) == base)
        require(credential.isNotBlank() && session.isNotBlank() && current())
        val connection = open(URL("$base/mobile/relay/config"))
        try {
            connection.instanceFollowRedirects = false
            connection.requestMethod = "GET"
            connection.useCaches = false
            connection.connectTimeout = 4000
            connection.readTimeout = 4000
            connection.setRequestProperty("Cache-Control", "no-store")
            connection.setRequestProperty("Authorization", "Bearer $credential")
            connection.setRequestProperty("X-Presence-Session", session)
            if (!current() || connection.responseCode != 200 ||
                !connection.contentType?.substringBefore(';')?.trim().equals("application/json", true)
            ) return null
            val bytes = ByteArrayOutputStream()
            connection.inputStream.use { input ->
                val buffer = ByteArray(1024)
                while (current()) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    if (bytes.size() + n > MAX_BYTES) throw IOException("oversized response")
                    bytes.write(buffer, 0, n)
                }
            }
            if (!current()) return null
            StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes.toByteArray())).toString()
        } finally {
            connection.disconnect()
        }
    }.getOrNull()
}
