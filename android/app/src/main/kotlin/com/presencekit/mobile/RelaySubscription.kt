package com.presencekit.mobile

import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.Proxy
import java.net.URI
import java.net.URL
import java.net.UnknownHostException
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import okhttp3.ConnectionPool
import okhttp3.Dns
import okhttp3.OkHttpClient
import okhttp3.Protocol
import okhttp3.Request
import okhttp3.Response

internal interface RelaySubscription {
    val responseCode: Int
    val inputStream: InputStream
    fun disconnect()
}

/** One lookup per connection. Neither route selection nor TLS may trigger a second lookup. */
internal class RelayAddresses(val host: String, addresses: List<InetAddress>) : Dns {
    private val targets = addresses.distinct()
    override fun lookup(hostname: String): List<InetAddress> {
        if (hostname != host || targets.isEmpty()) throw UnknownHostException("not an approved relay")
        return targets.toList()
    }

    fun matches(peer: InetAddress?) = peer != null && peer in targets

    companion object {
        fun checked(base: String, resolver: Dns = Dns.SYSTEM): RelayAddresses {
            val host = URI(requireNotNull(RelayLeaseContract.publicOrigin(base))).host
            val answers = resolver.lookup(host).toList()
            if (answers.isEmpty() || !answers.all(RelayLeaseContract::publicAddress)) {
                throw UnknownHostException("not a public relay")
            }
            return RelayAddresses(host, answers)
        }
    }
}

internal object RelayStreams {
    fun open(config: MobileNotificationService.RelayConfig, readMs: Int): RelaySubscription {
        if (!config.managed) return legacy(config, readMs)
        val approved = RelayAddresses.checked(config.baseUrl)
        return managed(config, approved, readMs, { RelayLeaseManager.current(config) })
    }

    internal fun managed(
        config: MobileNotificationService.RelayConfig,
        approved: RelayAddresses,
        readMs: Int,
        current: () -> Boolean,
        builder: OkHttpClient.Builder = OkHttpClient.Builder(),
    ): RelaySubscription {
        require(config.managed && RelayLeaseContract.validManaged(config))
        require(approved.host == URI(config.baseUrl).host)
        val once = AtomicBoolean(false)
        // Independent pool: another connection's route, DNS and TLS state are never reused.
        val client = builder
            .dns(approved)
            .proxy(Proxy.NO_PROXY)
            .protocols(listOf(Protocol.HTTP_1_1))
            .connectionPool(ConnectionPool(0, 1, TimeUnit.SECONDS))
            .followRedirects(false)
            .followSslRedirects(false)
            .retryOnConnectionFailure(false)
            .connectTimeout(8, TimeUnit.SECONDS)
            .readTimeout(readMs.toLong(), TimeUnit.MILLISECONDS)
            .addNetworkInterceptor { chain ->
                val socket = chain.connection()?.socket()
                if (!current() || !approved.matches(socket?.inetAddress) || !once.compareAndSet(false, true)) {
                    throw IOException("subscription not active")
                }
                val authenticated = chain.request().newBuilder()
                    .header("Authorization", "Bearer ${config.token}")
                    .build()
                chain.proceed(authenticated)
            }.build()
        val request = Request.Builder()
            .url("${config.baseUrl}/${config.topic}/sse")
            .get()
            .header("Accept", "text/event-stream")
            .header("Cache-Control", "no-cache")
            .build()
        val call = client.newCall(request)
        return object : RelaySubscription {
            @Volatile private var response: Response? = null
            override val responseCode get() = call.execute().also { response = it }.code
            override val inputStream get() = checkNotNull(response?.body).byteStream()
            override fun disconnect() {
                call.cancel()
                response?.close()
            }
        }
    }

    private fun legacy(config: MobileNotificationService.RelayConfig, readMs: Int): RelaySubscription {
        require(!config.managed && (config.token == null || config.baseUrl.startsWith("https://")))
        val url = URL("${config.baseUrl}/${config.topic}/sse")
        val connection = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            instanceFollowRedirects = false
            useCaches = false
            connectTimeout = 8000
            readTimeout = readMs
            setRequestProperty("Accept", "text/event-stream")
            setRequestProperty("Cache-Control", "no-cache")
            config.token?.let { setRequestProperty("Authorization", "Bearer $it") }
        }
        return object : RelaySubscription {
            override val responseCode get() = connection.responseCode
            override val inputStream get() = connection.inputStream
            override fun disconnect() = connection.disconnect()
        }
    }
}
