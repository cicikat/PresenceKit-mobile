package com.presencekit.mobile

import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.os.UserManager
import java.security.MessageDigest

internal interface UsageSource {
    fun granted(): Boolean
    fun awake(): Boolean
    fun rows(start: Long, end: Long, profile: UsageProfile): List<UsageRow>?
    fun choices(): List<Map<String, String>>
    fun forget()
}

internal class AndroidUsageSource(private val context: Context) : UsageSource {
    private val seen = linkedMapOf<String, String>()

    @Suppress("DEPRECATION")
    override fun granted(): Boolean = Build.VERSION.SDK_INT >= 28 && runCatching {
        context.getSystemService(AppOpsManager::class.java).checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName,
        ) == AppOpsManager.MODE_ALLOWED
    }.getOrDefault(false)

    override fun awake(): Boolean =
        context.getSystemService(UserManager::class.java).isUserUnlocked &&
            context.getSystemService(PowerManager::class.java).isInteractive &&
            !context.getSystemService(KeyguardManager::class.java).isKeyguardLocked

    override fun choices() = seen.map { mapOf("id" to it.key, "label" to it.value) }

    override fun forget() = seen.clear()

    @Suppress("DEPRECATION")
    override fun rows(start: Long, end: Long, profile: UsageProfile): List<UsageRow>? {
        if (Build.VERSION.SDK_INT < 28 || !granted() || !awake()) return null
        val stream = context.getSystemService(UsageStatsManager::class.java).queryEvents(start, end) ?: return null
        val row = UsageEvents.Event()
        val rows = mutableListOf<UsageRow>()
        val cache = mutableMapOf<String, UsageTag?>()
        while (stream.hasNextEvent()) {
            if (!stream.getNextEvent(row) || rows.size > 12_000) return null
            if (row.timeStamp !in start until end) continue
            // MOVE_TO_* have the same Android integer constants as RESUMED / PAUSED since API 29.
            val kind = when (row.eventType) {
                UsageEvents.Event.MOVE_TO_FOREGROUND -> UsageKind.RESUME
                UsageEvents.Event.MOVE_TO_BACKGROUND, UsageEvents.Event.ACTIVITY_STOPPED -> UsageKind.END
                UsageEvents.Event.SCREEN_INTERACTIVE -> UsageKind.ON
                UsageEvents.Event.SCREEN_NON_INTERACTIVE -> UsageKind.OFF
                UsageEvents.Event.KEYGUARD_SHOWN -> UsageKind.LOCK
                UsageEvents.Event.KEYGUARD_HIDDEN -> UsageKind.UNLOCK
                UsageEvents.Event.DEVICE_SHUTDOWN, UsageEvents.Event.DEVICE_STARTUP -> UsageKind.RESET
                else -> continue
            }
            val pkg = row.packageName.orEmpty()
            if (kind == UsageKind.RESUME && pkg !in cache && profile.consent.detail != "total") {
                cache[pkg] = tag(pkg, profile)
            }
            rows.add(UsageRow(row.timeStamp, kind, pkg, row.className.orEmpty(), cache[pkg]))
        }
        return rows
    }

    @Suppress("DEPRECATION")
    private fun tag(pkg: String, profile: UsageProfile): UsageTag? {
        if (pkg.isBlank() || pkg == context.packageName || sensitive.containsMatchIn(pkg)) return null
        val pm = context.packageManager
        val info = runCatching { pm.getApplicationInfo(pkg, 0) }.getOrNull() ?: return null
        val category = when (info.category) {
            ApplicationInfo.CATEGORY_GAME -> "games"
            ApplicationInfo.CATEGORY_AUDIO, ApplicationInfo.CATEGORY_VIDEO -> "media"
            ApplicationInfo.CATEGORY_SOCIAL -> "social"
            ApplicationInfo.CATEGORY_NEWS -> "reading"
            ApplicationInfo.CATEGORY_PRODUCTIVITY -> "work"
            else -> return null
        }
        val label = runCatching { pm.getApplicationLabel(info).toString().trim() }.getOrNull() ?: return null
        if (label.isEmpty() || label == pkg || sensitive.containsMatchIn(label) || label.any { it.isISOControl() }) return null
        val id = MessageDigest.getInstance("SHA-256").digest((profile.salt + pkg).toByteArray())
            .joinToString("") { "%02x".format(it) }
        if (seen.size < 64) seen[id] = label.take(48)
        return UsageTag(category, profile.consent.aliases[id]?.takeIf { profile.consent.detail == "alias" })
    }

    companion object {
        private val sensitive = Regex(
            "bank|finance|wallet|alipay|tenpay|payment|pay$|crypto|authenticat|security|password|otp|health|medical|" +
                "clinic|hospital|pharmacy|patient|diagnos|支付|银行|钱包|理财|证券|保险|认证|令牌|密码|医疗|问诊|医院|健康|药房",
            RegexOption.IGNORE_CASE,
        )
    }
}
