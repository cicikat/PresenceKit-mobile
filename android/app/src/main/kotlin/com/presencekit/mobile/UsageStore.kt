package com.presencekit.mobile

import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileNotFoundException
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

internal data class UsageConsent(
    val enabled: Boolean = false,
    val review: Boolean = false,
    val statistics: Boolean = false,
    val detail: String = "total",
    val aliases: Map<String, String> = emptyMap(),
) {
    fun fields() = mapOf(
        "enabled" to enabled, "review" to review, "statistics" to statistics,
        "detail" to detail, "aliases" to aliases,
    )

    companion object {
        private val aliasPattern = Regex("[\\p{L}\\p{N}_ -]{1,24}")

        fun from(data: Map<*, *>): UsageConsent {
            val detail = data["detail"] as? String ?: "total"
            require(detail in setOf("total", "category", "alias"))
            val input = data["aliases"] as? Map<*, *> ?: emptyMap<String, String>()
            require(input.size <= 64)
            val aliases = input.entries.associate { (id, name) ->
                require(id is String && id.matches(Regex("[0-9a-f]{64}")))
                require(name is String && name.isNotBlank() && name.matches(aliasPattern))
                id to name.trim()
            }
            return UsageConsent(data["enabled"] == true, data["review"] == true, data["statistics"] == true, detail, aliases)
        }
    }
}

internal class UsageProfile(
    val salt: String = UUID.randomUUID().toString(),
    var consent: UsageConsent = UsageConsent(),
    var lastAt: Long = 0,
    var book: UsageBook = UsageBook(),
) {
    fun configure(next: UsageConsent) {
        if (!next.statistics || next.detail != consent.detail || next.aliases != consent.aliases) {
            if (!next.statistics) book = UsageBook() else book.days.forEach { it.totals.clear() }
        }
        if (next != consent) lastAt = 0L
        consent = next
    }

    fun encode(): String {
        val days = book.days.map { day ->
            mapOf(
                "date" to day.date.toString(), "zone" to day.zone.id, "screen" to day.screen,
                "sessions" to day.sessions, "coverage" to day.coverage,
                "first" to day.firstAt, "until" to day.untilAt,
                "totals" to day.totals.map { (tag, time) -> tag.fields() + ("duration" to time) },
            )
        }
        return JSONObject(consent.fields()).put("salt", salt).put("last", lastAt)
            .put("days", JSONArray(days)).toString()
    }

    companion object {
        fun decode(source: String): UsageProfile {
            val obj = JSONObject(source)
            val aliases = obj.getJSONObject("aliases")
            val consent = UsageConsent.from(
                mapOf(
                    "enabled" to obj.getBoolean("enabled"),
                    "review" to obj.getBoolean("review"),
                    "statistics" to obj.getBoolean("statistics"),
                    "detail" to obj.getString("detail"),
                    "aliases" to aliases.keys().asSequence().associateWith { aliases.getString(it) },
                ),
            )
            val profile = UsageProfile(obj.getString("salt"), consent, obj.getLong("last"))
            val days = obj.getJSONArray("days")
            repeat(days.length()) { index ->
                val row = days.getJSONObject(index)
                val day = UsageDay(
                    LocalDate.parse(row.getString("date")), ZoneId.of(row.getString("zone")),
                    row.getLong("screen"), row.getInt("sessions"), row.getLong("coverage"),
                    row.getLong("first"), row.getLong("until"),
                )
                val totals = row.getJSONArray("totals")
                repeat(totals.length()) { i ->
                    val item = totals.getJSONObject(i)
                    val tag = UsageTag(item.getString("category"), if (item.has("alias")) item.getString("alias") else null)
                    day.totals[tag] = item.getLong("duration")
                }
                profile.book.days.add(day)
            }
            return profile
        }
    }
}

/** Device-private, excluded from Android Auto Backup. Policy tombstones survive deleting observations. */
internal class UsageStore(private val dir: File) {
    private fun file(scope: String, suffix: String): AtomicFile {
        require(scope.matches(Regex("[a-fA-F0-9]{64}")))
        return AtomicFile(File(dir, scope + suffix))
    }

    fun load(scope: String): UsageProfile = read(file(scope, ".usage"))?.let { UsageProfile.decode(it) } ?: UsageProfile()

    fun save(scope: String, value: UsageProfile) = write(file(scope, ".usage"), value.encode())

    fun clear(scope: String) = file(scope, ".usage").delete()

    fun state(scope: String): String? = read(file(scope, ".policy"))

    fun saveState(scope: String, value: String?) {
        val dest = file(scope, ".policy")
        if (value == null) dest.delete() else {
            require(value.length <= 8192)
            write(dest, value)
        }
    }

    fun prune(now: Long, zone: ZoneId) {
        dir.listFiles()?.filter { it.name.matches(Regex("[a-fA-F0-9]{64}\\.usage")) }?.forEach {
            runCatching {
                val scope = it.nameWithoutExtension
                val profile = load(scope)
                val count = profile.book.days.size
                profile.book.trim(now, zone)
                if (count != profile.book.days.size) save(scope, profile)
            }
        }
    }

    private fun read(file: AtomicFile): String? =
        try { file.readFully().toString(Charsets.UTF_8) } catch (_: FileNotFoundException) { null }

    private fun write(file: AtomicFile, data: String) {
        check(dir.isDirectory || dir.mkdirs())
        val output = file.startWrite()
        try {
            output.write(data.toByteArray(Charsets.UTF_8))
            file.finishWrite(output)
        } catch (failure: Exception) {
            file.failWrite(output)
            throw failure
        }
    }
}
