package com.presencekit.mobile

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** All intervals use [from, until). No package, activity or event history is persisted. */
internal data class UsageTag(val category: String, val alias: String? = null) {
    fun fields(prefix: String = ""): Map<String, Any> = buildMap {
        put(prefix + "category", category)
        alias?.let { put(prefix + "alias", it) }
    }
}

internal enum class UsageKind { RESUME, END, OFF, ON, LOCK, UNLOCK, RESET }

internal data class UsageRow(
    val at: Long,
    val kind: UsageKind,
    val app: String = "",
    val activity: String = "",
    val tag: UsageTag? = null,
)

internal data class UsageDay(
    val date: LocalDate,
    val zone: ZoneId,
    var screen: Long = 0L,
    var sessions: Int = 0,
    var coverage: Long = 0L,
    var firstAt: Long = Long.MAX_VALUE,
    var untilAt: Long = 0L,
    val totals: MutableMap<UsageTag, Long> = mutableMapOf(),
)

internal class UsageBook(val days: MutableList<UsageDay> = mutableListOf()) {
    fun trim(now: Long, zone: ZoneId) {
        val today = Instant.ofEpochMilli(now).atZone(zone).toLocalDate()
        days.removeAll { it.date < today.minusDays(34) || it.date > today.plusDays(1) }
    }

    fun add(from: Long, until: Long, zone: ZoneId, awake: Boolean, session: Boolean, tag: UsageTag?) {
        // A backward wall-clock correction must not double-count an interval, even after restart.
        var start = maxOf(from, days.maxOfOrNull { it.untilAt } ?: 0L)
        while (start < until) {
            val date = Instant.ofEpochMilli(start).atZone(zone).toLocalDate()
            val end = minOf(until, date.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli())
            val day = days.firstOrNull { it.date == date && it.zone == zone }
                ?: UsageDay(date, zone).also { days.add(it) }
            val duration = end - start
            day.firstAt = minOf(day.firstAt, start)
            day.untilAt = end
            day.coverage += duration
            if (awake) {
                day.screen += duration
                if (session && start == from) day.sessions++
                if (tag != null) day.totals[tag] = (day.totals[tag] ?: 0L) + duration
            }
            start = end
        }
    }

    fun summary(now: Long, zone: ZoneId, weekly: Boolean, detail: String): Map<String, Any> {
        val today = Instant.ofEpochMilli(now).atZone(zone).toLocalDate()
        val first = if (weekly) today.minusDays(today.dayOfWeek.value - 1L) else today.withDayOfMonth(1)
        val startAt = first.atStartOfDay(zone).toInstant().toEpochMilli()
        val inPeriod = days.filter { it.date in first..today && it.coverage > 0 }
        // Old-zone buckets straddling the requested boundary cannot be split after aggregation.
        val selected = inPeriod.filter { it.firstAt >= startAt && it.untilAt <= now }
        val aggregate = mutableMapOf<UsageTag, Long>()
        if (detail != "total") {
            for (day in selected) for ((tag, duration) in day.totals) {
                val key = if (detail == "alias") tag else UsageTag(tag.category)
                aggregate[key] = (aggregate[key] ?: 0L) + duration
            }
        }
        return mapOf(
            "observed_at" to now / 1000,
            "start_at" to startAt / 1000,
            "timezone" to zone.id,
            "covered_days" to selected.map { it.date }.distinct().size,
            "period_days" to (today.toEpochDay() - first.toEpochDay() + 1).toInt(),
            "interactive_seconds" to selected.sumOf { it.screen } / 1000,
            "sessions" to selected.sumOf { it.sessions },
            "top" to aggregate.entries.sortedByDescending { it.value }.filter { it.value >= 1000 }
                .take(5).map { it.key.fields() + ("seconds" to it.value / 1000) },
            "mixed_timezone" to inPeriod.any { it.zone != zone },
        )
    }
}

/**
 * One in-memory cursor per active scope. Only a closed, unambiguous interval can
 * describe the last external app. A return to PresenceKit never implies that
 * the other process is still running, nor that someone was watching the screen.
 */
internal class UsageWindow(
    var cursor: Long,
    val zone: ZoneId,
    private val host: String,
    private var awake: Boolean = true,
) {
    private data class Segment(val app: String, val tag: UsageTag?, val from: Long, val until: Long)
    private val active = mutableMapOf<Pair<String, String>, UsageRow>()
    private var last: Segment? = null
    private var previous: Segment? = null
    private val switches = ArrayDeque<Long>()
    private val screen = ArrayDeque<Pair<Long, Long>>()
    private var session = false
    private var locked = false
    private var pending: Segment? = null

    fun consume(rows: List<UsageRow>, end: Long, book: UsageBook?) {
        if (end <= cursor) return
        for (row in rows.filter { it.at in cursor until end }.distinct().sortedBy { it.at }) {
            advance(row.at, book)
            when (row.kind) {
                UsageKind.ON, UsageKind.UNLOCK -> {
                    if (row.kind == UsageKind.UNLOCK) locked = false
                    if (!awake && !locked) session = true
                    awake = !locked
                }
                UsageKind.OFF, UsageKind.RESET, UsageKind.LOCK -> {
                    if (row.kind != UsageKind.OFF) locked = true
                    awake = false
                    pending = null
                    active.clear()
                    last = null
                    previous = null
                    switches.clear()
                }
                UsageKind.RESUME -> if (awake && row.app.isNotEmpty()) {
                    active[row.app to row.activity] = row
                }
                UsageKind.END -> {
                    active.remove(row.app to row.activity)
                    val segment = pending
                    if (segment?.app == row.app && active.keys.none { it.first == row.app }) {
                        close(segment)
                        pending = null
                    }
                }
            }
        }
        advance(end, book)
        while (screen.isNotEmpty() && screen.first().second <= end - HOUR) screen.removeFirst()
        while (switches.isNotEmpty() && switches.first() <= end - 300_000) switches.removeFirst()
        if ((last?.until ?: 0L) < end - 60_000) {
            last = null
            previous = null
        }
    }

    private fun advance(at: Long, book: UsageBook?) {
        if (cursor >= at) return
        val unique = active.values.distinctBy { it.app }.singleOrNull()?.takeIf { it.app != host }
        if (awake) {
            val prior = screen.lastOrNull()
            if (prior != null && prior.second == cursor) screen.removeLast()
            screen.addLast((if (prior?.second == cursor) prior.first else cursor) to at)
        }
        if (unique != null && awake) {
            val start = pending?.takeIf { it.app == unique.app && it.until == cursor }?.from ?: cursor
            pending = Segment(unique.app, unique.tag, start, at)
        } else if (active.isNotEmpty()) {
            // Host-only and ambiguous multi-window time never count for a third party.
            pending = null
            if (active.values.distinctBy { it.app }.size > 1) {
                last = null
                previous = null
            }
        }
        book?.add(cursor, at, zone, awake, session, unique?.tag)
        session = false
        cursor = at
    }

    private fun close(segment: Segment) {
        val prior = last
        val gap = if (prior == null) Long.MAX_VALUE else segment.from - prior.until
        if (prior != null && prior.app == segment.app && gap in 0..1500) {
            last = segment.copy(from = prior.from)
            return
        }
        previous = prior?.takeIf { it.app != segment.app && gap in 0..5_000 }
        if (previous != null) switches.addLast(segment.from)
        last = segment
    }

    fun recent(now: Long, detail: String, observing: Boolean = false): Map<String, Any> = buildMap {
        // Open intervals are only evidence during a live, unlocked, unambiguous background sample.
        val live = pending?.takeIf {
            observing && awake && it.until == now && now - it.from in 1..86_400_000L &&
                active.values.isNotEmpty() && active.values.all { row -> row.app == it.app }
        }
        val lastClosed = last?.takeIf { awake && live == null && now - it.until in 0 until 60_000L }
        put("observed_at", (lastClosed?.until ?: now) / 1000L)
        put("status", if (!awake) "screen_off" else if (screen.isEmpty()) "unknown" else "available")
        if (!awake || screen.isEmpty()) return@buildMap
        put("interactive_seconds", screen.sumOf { (a, b) -> (b - maxOf(a, now - HOUR)).coerceAtLeast(0L) } / 1000L)
        if (detail == "total") return@buildMap
        if (live != null) {
            val label = live.tag ?: return@buildMap
            val justBefore = last?.takeIf { it.app != live.app && live.from - it.until in 0..5000 && it.tag != null }
            val duration = (now - live.from) / 1000
            putAll(label.fields())
            put("continuous_seconds", duration)
            put("switches_5m", (switches.size + if (justBefore != null && duration < 300) 1 else 0).coerceAtMost(300))
            put("transition", when {
                duration >= 30 -> "continued"
                justBefore != null -> "switched"
                else -> "opened"
            })
            if (duration < 30) justBefore?.tag?.let { putAll(it.fields("previous_")) }
            return@buildMap
        }
        if (lastClosed == null) return@buildMap
        put("switches_5m", switches.size.coerceAtMost(300))
        if (lastClosed.tag == null) return@buildMap
        putAll(lastClosed.tag.fields())
        put("continuous_seconds", (lastClosed.until - lastClosed.from) / 1000)
        put("transition", if (previous?.tag != null) "switched" else "background")
        previous?.tag?.let { putAll(it.fields("previous_")) }
    }

    companion object {
        const val HOUR = 3_600_000L
    }
}
