package com.presencekit.mobile

import android.content.Context
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import java.security.MessageDigest
import java.util.concurrent.Executors

private fun digest(vararg parts: String): String {
    val sha = MessageDigest.getInstance("SHA-256")
    parts.forEach { part ->
        val bytes = part.toByteArray(Charsets.UTF_8)
        sha.update(bytes.size.toString().toByteArray())
        sha.update(':'.code.toByte())
        sha.update(bytes)
    }
    return sha.digest().joinToString("") { "%02x".format(it) }
}

internal class RelayBinding(
    val origin: String,
    val owner: String,
    val character: String,
    val credential: String,
    profile: String,
) {
    val principal = digest(profile, origin, owner, character, credential)
    fun scope(session: String) = digest(principal, session)
}

/** Active grants are intentionally process-local. Encrypted records alone never authorize SSE. */
internal class RelayLeaseBook(
    private val storage: SecureCredentialStorage,
    private val prefs: SharedPreferences,
    private val clock: () -> Long = { System.currentTimeMillis() / 1000 },
    private val elapsed: () -> Long = SystemClock::elapsedRealtime,
) {
    private val pointer = "managedRelaySlot"
    private val manual = "originalManualRelayPrincipal"
    @Volatile private var epoch = 0L
    private var scope: String? = null
    private var principal: String? = null
    private var decision: RelayLeaseContract.Decision? = null
    private var expires = 0L
    private var deadline = 0L
    private var retryAfter = 0L

    init { removeSecret() }

    fun pinManual(binding: RelayBinding) {
        if (!prefs.contains(manual) && BackendSecurityPolicy.relayBaseUrl(prefs) != null) {
            prefs.edit().putString(manual, binding.principal).commit()
        }
    }

    private fun removeSecret() {
        val slot = prefs.getString(pointer, null) ?: return
        if (slot.matches(Regex("pk23b_[0-9a-f]{64}"))) storage.delete(slot)
        prefs.edit().remove(pointer).apply()
    }

    fun current(id: Long) = id == epoch

    @Synchronized fun clear() {
        epoch++
        decision = null
        scope = null
        principal = null
        retryAfter = 0
        removeSecret()
    }

    @Synchronized fun begin(binding: RelayBinding, session: String): Long? {
        val tag = binding.scope(session)
        if (scope == tag && elapsed() < retryAfter) return null
        if (scope != tag) clear()
        decision = null
        scope = tag
        principal = binding.principal
        retryAfter = elapsed() + 30_000
        return ++epoch
    }

    @Synchronized fun complete(id: Long, body: String?, grantEnd: Long): Long? {
        if (!current(id) || scope == null) return null
        val now = clock()
        val value = body?.let { RelayLeaseContract.parse(it, now, grantEnd) }
        decision = null
        removeSecret()
        expires = when (value) {
            is RelayLeaseContract.Managed -> {
                val slot = "pk23b_$scope"
                if (!prefs.edit().putString(pointer, slot).commit() ||
                    !storage.write(slot, body) || storage.read(slot) != body
                ) {
                    removeSecret()
                    return null
                }
                value.expires
            }
            RelayLeaseContract.Legacy -> {
                if (prefs.getString(manual, null) != principal) return null
                minOf(grantEnd, now + 86400)
            }
            else -> return null
        }
        val duration = (expires * 1000 - (now * 1000 + 999)).coerceAtLeast(1)
        deadline = elapsed() + duration
        retryAfter = minOf(deadline, elapsed() + 300_000)
        decision = value
        return duration
    }

    @Synchronized fun route(
        binding: RelayBinding,
        legacy: () -> MobileNotificationService.RelayConfig?,
    ): MobileNotificationService.RelayConfig? {
        if (principal != binding.principal || elapsed() >= deadline || clock() >= expires) return null
        return when (val value = decision) {
            is RelayLeaseContract.Managed ->
                MobileNotificationService.RelayConfig(value.base, value.topic, value.secret, epoch, true)
            RelayLeaseContract.Legacy -> legacy()?.let {
                if (it.token != null && !it.baseUrl.startsWith("https://")) null
                else MobileNotificationService.RelayConfig(it.baseUrl, it.topic, it.token, epoch, false)
            }
            else -> null
        }
    }

    @Synchronized fun valid(id: Long): Boolean =
        current(id) && decision != null && elapsed() < deadline && clock() < expires
}

internal object RelayLeaseManager {
    private val main by lazy { Handler(Looper.getMainLooper()) }
    private val io by lazy { Executors.newFixedThreadPool(2) }
    @Volatile private var state: RelayLeaseBook? = null
    private var expiration: Runnable? = null
    @Volatile private var grantOwner: String? = null

    private fun binding(context: Context, prefs: SharedPreferences): RelayBinding? {
        val origin = BackendSecurityPolicy.originFor(prefs.getString("backendBaseUrl", null).orEmpty()) ?: return null
        val configuredOwner = BackendSecurityPolicy.ownerUserId(prefs)
        val owner = configuredOwner.ifBlank { grantOwner.orEmpty() }
        val role = prefs.getString("sessionCharacterId.$origin|$configuredOwner", null)?.trim().orEmpty()
        val credential = BackendSecurityPolicy.adminToken(context, prefs)
        if (owner.isEmpty() || role.isEmpty() || credential.isEmpty()) return null
        return RelayBinding(origin, owner, role, credential, context.packageName)
    }

    fun prepare(context: Context, prefs: SharedPreferences) {
        if (state == null) state = RelayLeaseBook(AndroidKeystoreCredentialStore(context.applicationContext), prefs)
        binding(context, prefs)?.let { state?.pinManual(it) }
    }

    fun clear() {
        val book = state ?: return
        grantOwner = null
        book.clear()
        if (Looper.myLooper() == Looper.getMainLooper()) changed() else main.post { changed() }
    }

    private fun changed() {
        expiration?.let { main.removeCallbacks(it) }
        expiration = null
        val service = MobileNotificationService.instance ?: return
        if (FcmPush.foreground || !MobileNotificationService.isServiceRunning) return
        service.pauseConsumer(refresh = false)
        service.background()
    }

    fun refresh(context: Context, prefs: SharedPreferences, args: Map<*, *>?) {
        if (args == null) return clear()
        grantOwner = args["owner"] as? String
        prepare(context, prefs)
        val book = state ?: return
        val live = binding(context, prefs)
        val session = args["session"] as? String
        val until = (args["expires"] as? Number)?.toLong() ?: 0
        if (live == null || session.isNullOrEmpty() || session.length > 512 ||
            !session.all { it.code in 33..126 } || until <= System.currentTimeMillis() / 1000 ||
            !live.origin.startsWith("https://") || live.origin != args["origin"] ||
            live.owner != args["owner"] || live.character != args["character"] ||
            NotificationBar.gate(context, prefs) != null
        ) return clear()
        val id = book.begin(live, session) ?: return
        val app = context.applicationContext
        io.execute {
            val body = RelayLeaseContract.fetch(live.origin, live.credential, session, { book.current(id) })
            main.post {
                if (!book.current(id)) return@post
                if (binding(app, prefs)?.principal != live.principal || NotificationBar.gate(app, prefs) != null) {
                    clear()
                    return@post
                }
                val delay = book.complete(id, body, until)
                changed()
                if (delay != null) {
                    expiration = Runnable { if (book.current(id)) clear() }.also { main.postDelayed(it, delay) }
                }
            }
        }
    }

    fun route(context: Context, prefs: SharedPreferences, manual: () -> MobileNotificationService.RelayConfig?): MobileNotificationService.RelayConfig? {
        val book = state ?: return null
        if (!prefs.getBoolean(NotificationBar.ENABLED, false)) return null
        return book.route(binding(context, prefs) ?: return null, manual)
    }

    fun current(config: MobileNotificationService.RelayConfig): Boolean = state?.valid(config.leaseId) == true

    fun rejected(config: MobileNotificationService.RelayConfig) {
        main.post { if (state?.current(config.leaseId) == true) clear() }
    }
}
