package com.presencekit.mobile

import android.app.Activity
import android.app.AppOpsManager
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.time.ZoneId
import java.util.concurrent.Executors

internal class PhoneUsageSession(
    private val store: UsageStore,
    private val source: UsageSource,
    private val host: String,
    private val clock: () -> Long = System::currentTimeMillis,
    private val zone: () -> ZoneId = ZoneId::systemDefault,
) {
    private var active: String? = null
    private var window: UsageWindow? = null
    private var review = false
    private var resumed = false

    fun foreground(value: Boolean) {
        resumed = value
        if (!review || !source.granted()) window = null
    }

    fun forget() {
        active = null
        review = false
        window = null
        source.forget()
    }

    fun call(method: String, args: Map<*, *>): Map<String, Any?> {
        val scope = requireNotNull(args["scope"] as? String)
        if (method == "saveState" || method == "loadState") {
            if (method == "saveState") {
                require(args["state"] == null || args["state"] is String)
                store.saveState(scope, args["state"] as? String)
            }
            return mapOf("state" to store.state(scope))
        }
        if (method == "clear") {
            if (scope == active) forget()
            store.clear(scope)
        }
        val now = clock()
        val tz = zone()
        val profile = store.load(scope)
        val granted = source.granted()
        if (scope != active || !granted) forget()
        if (method == "configure") {
            val next = UsageConsent.from(args)
            if (!next.enabled || next != profile.consent) forget()
            profile.configure(next)
            store.save(scope, profile)
        }
        val config = profile.consent
        val extras = mutableMapOf<String, Any>()
        if (granted && config.enabled) {
            active = scope
            review = config.review
            if (method == "apps") extras["apps"] = source.choices()
            if (resumed && source.awake() && window == null) window = UsageWindow(now, tz, host)
        } else if (method == "apps") extras["apps"] = emptyList<Any>()
        if (method == "sample") {
            val summary = mutableMapOf<String, Any>()
            val prior = window
            val reason = when {
                !config.enabled || !resumed -> "paused"
                !granted -> "unavailable"
                !source.awake() -> "screen_off"
                prior == null -> "unknown"
                prior.zone != tz || now < prior.cursor || now - prior.cursor > MAX_REVIEW -> "unknown"
                else -> null
            }
            val events = if (reason != null || prior == null) null
            else if (now == prior.cursor) emptyList()
            else runCatching { source.rows(prior.cursor, now, profile) }.getOrNull()
            if (reason != null || events == null || prior == null || !source.granted() || !source.awake()) {
                window = null
                if (!source.granted()) forget()
                if (args["recent"] == true) summary["recent"] = mapOf(
                    "status" to (reason ?: "unavailable"), "observed_at" to now / 1000,
                )
            } else {
                profile.book.trim(now, tz)
                prior.consume(events, now, profile.book.takeIf { config.statistics })
                if (args["recent"] == true) summary["recent"] = prior.recent(now, config.detail)
                if (args["history"] == true && config.statistics) {
                    summary["week"] = profile.book.summary(now, tz, true, config.detail)
                    summary["month"] = profile.book.summary(now, tz, false, config.detail)
                }
                if (prior.recent(now, config.detail)["status"] == "available") profile.lastAt = now / 1000
                store.save(scope, profile)
            }
            extras["summary"] = summary
        }
        return config.fields() + mapOf(
            "supported" to true, "granted" to source.granted(), "continuous_supported" to false,
            "last_sample_at" to profile.lastAt,
        ) + extras
    }

    companion object {
        private const val MAX_REVIEW = 24 * UsageWindow.HOUR
    }
}

internal class PhoneUsageBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "presencekit/phone_usage")
    private val supported = Build.VERSION.SDK_INT >= 28
    private val source = AndroidUsageSource(activity.applicationContext)
    private val store = UsageStore(File(activity.noBackupFilesDir, "phone-usage-v1"))
    private val session = if (supported) PhoneUsageSession(store, source, activity.packageName) else null
    private var generation = 0L
    private var disposed = false
    private val ops = activity.getSystemService(AppOpsManager::class.java)
    private val watcher = AppOpsManager.OnOpChangedListener { _, _ ->
        activity.runOnUiThread {
            if (!disposed) {
                generation++
                worker.execute { session?.forget() }
            }
        }
    }

    init {
        if (supported) {
            worker.execute { store.prune(System.currentTimeMillis(), ZoneId.systemDefault()) }
            runCatching { ops.startWatchingMode(AppOpsManager.OPSTR_GET_USAGE_STATS, activity.packageName, watcher) }
        }
        channel.setMethodCallHandler(::handle)
    }

    fun foreground(value: Boolean) {
        generation++
        worker.execute { session?.foreground(value) }
    }

    fun dispose() {
        disposed = true
        generation++
        channel.setMethodCallHandler(null)
        if (supported) runCatching { ops.stopWatchingMode(watcher) }
        worker.execute { session?.forget() }
    }

    internal fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in methods) return result.notImplemented()
        val target = session
        if (target == null) {
            result.success(UsageConsent().fields() + mapOf(
                "supported" to false, "granted" to false, "continuous_supported" to false, "last_sample_at" to 0,
            ))
            return
        }
        if (call.method == "openSettings") {
            runCatching { activity.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)) }
                .onFailure { return result.error("unavailable", null, null) }
        }
        if (call.method == "configure" || call.method == "clear") generation++
        val issued = generation
        worker.execute {
            val outcome = runCatching { target.call(call.method, call.arguments as Map<*, *>) }
            activity.runOnUiThread {
                if (disposed) return@runOnUiThread
                if (call.method in setOf("apps", "sample") && (issued != generation || !source.granted() &&
                        outcome.getOrNull()?.get("granted") == true)) {
                    result.error("scope_changed", null, null)
                } else outcome.fold(result::success) { result.error("usage_unavailable", null, null) }
            }
        }
    }

    companion object {
        private val methods = setOf("status", "configure", "sample", "clear", "apps", "openSettings", "loadState", "saveState")
        private val worker = Executors.newSingleThreadExecutor()
    }
}
