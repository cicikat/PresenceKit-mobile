package com.presencekit.mobile

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import org.junit.Assert.*
import org.junit.Test

class UsageWindowTest {
    private val zone = ZoneId.of("Asia/Shanghai")
    private val start = Instant.parse("2026-11-30T15:59:50Z").toEpochMilli()
    private val game = UsageTag("games", "猫")
    private val work = UsageTag("work")

    private fun row(s: Int, kind: UsageKind, app: String = "", activity: String = "a", tag: UsageTag? = null) =
        UsageRow(start + s * 1000L, kind, app, activity, tag)

    @Test
    fun `only fresh unambiguous live sessions project open transitions and stop on lock`() {
        val stream = UsageWindow(start, zone, "host")
        stream.consume(listOf(row(1, UsageKind.RESUME, "app1", tag = game)), start + 9_000, null)
        assertNull(stream.recent(start + 9_000, "alias")["alias"])
        val open = stream.recent(start + 9_000, "alias", true)
        assertEquals("猫", open["alias"])
        assertEquals("opened", open["transition"])
        assertEquals(8L, open["continuous_seconds"])
        assertNull(stream.recent(start + 9_000, "total", true)["category"])
        assertNull(stream.recent(start + 90_000, "alias", true)["category"])
        stream.consume(emptyList(), start + 40_000, null)
        assertEquals("continued", stream.recent(start + 40_000, "alias", true)["transition"])
        stream.consume(listOf(row(41, UsageKind.END, "app1"), row(42, UsageKind.RESUME, "app2", tag = work)),
            start + 45_000, null)
        val switched = stream.recent(start + 45_000, "alias", true)
        assertEquals("switched", switched["transition"])
        assertEquals("猫", switched["previous_alias"])
        assertEquals("work", switched["category"])
        assertFalse(switched.toString().contains("app1"))
        stream.consume(listOf(row(47, UsageKind.RESUME, "app3", tag = game)), start + 50_000, null)
        assertNull(stream.recent(start + 50_000, "alias", true)["category"])
        stream.consume(listOf(row(51, UsageKind.LOCK)), start + 52_000, null)
        assertEquals("screen_off", stream.recent(start + 52_000, "alias", true)["status"])
    }

    @Test
    fun `same application activities union and switches dedup across overlapping reads`() {
        val window = UsageWindow(start, zone, "host")
        val book = UsageBook()
        val rows = listOf(
            row(0, UsageKind.RESUME, "a", tag = game),
            row(1, UsageKind.RESUME, "a", tag = game),
            row(2, UsageKind.RESUME, "a", "b", game),
            row(4, UsageKind.END, "a"),
            row(6, UsageKind.END, "a", "b"),
            row(6, UsageKind.RESUME, "b", tag = work),
            row(12, UsageKind.END, "b"),
            row(13, UsageKind.RESUME, "host"),
        )
        window.consume(rows, start + 5_000, book)
        window.consume(rows + rows, start + 14_000, book)
        window.consume(rows, start + 14_000, book)
        val recent = window.recent(start + 14_000, "alias")
        assertEquals("switched", recent["transition"])
        assertEquals(1, recent["switches_5m"])
        assertEquals("猫", recent["previous_alias"])
        assertEquals("work", recent["category"])
        assertEquals(6L, recent["continuous_seconds"])
        assertEquals(14L, recent["interactive_seconds"])
        assertEquals(2, book.days.size)
        assertEquals(10_000L, book.days[0].screen)
        assertEquals(6_000L, book.days[0].totals[game])
        assertEquals(4_000L, book.days[1].screen)
        assertEquals(4L, book.summary(start + 14_000, zone, false, "total")["interactive_seconds"])
        assertEquals(14L, book.summary(start + 14_000, zone, true, "total")["interactive_seconds"])
        assertFalse(window.recent(start + 14_000, "total").containsKey("category"))
        assertFalse(window.recent(start + 72_000, "alias").containsKey("category"))
    }

    @Test
    fun `multiwindow does not assign simultaneous time or infer sleeping`() {
        val window = UsageWindow(start, zone, "host")
        val book = UsageBook()
        val rows = listOf(
            row(0, UsageKind.RESUME, "media", tag = game),
            row(1, UsageKind.RESUME, "editor", tag = work),
            row(4, UsageKind.END, "media"),
            row(4, UsageKind.END, "editor"),
        )
        window.consume(rows, start + 5_000, book)
        assertFalse(window.recent(start + 5_000, "alias").containsKey("category"))
        assertEquals(1_000L, book.days.single().totals.values.sum())
        assertEquals(5_000L, book.days.single().screen)
        window.consume(listOf(row(6, UsageKind.OFF)), start + 8_000, book)
        assertEquals("screen_off", window.recent(start + 8_000, "alias")["status"])
        window.consume(listOf(row(9, UsageKind.ON), row(10, UsageKind.RESET)), start + 18_000, book)
        assertEquals(7_000L, book.days.sumOf { it.screen })
        assertEquals(1, book.days.sumOf { it.sessions })
    }

    @Test
    fun `missing end and redacted applications never invent a name`() {
        val window = UsageWindow(start, zone, "host")
        window.consume(listOf(row(0, UsageKind.RESUME, "private.raw", tag = game)), start + 5_000, null)
        assertFalse(window.recent(start + 5_000, "alias").containsKey("category"))
        window.consume(
            listOf(
                row(5, UsageKind.END, "private.raw"), row(6, UsageKind.RESUME, "hidden"),
                row(7, UsageKind.END, "hidden"), row(8, UsageKind.RESUME, "host"),
            ),
            start + 9_000, null,
        )
        val recent = window.recent(start + 9_000, "alias")
        assertFalse(recent.containsKey("category"))
        assertFalse(recent.toString().contains("private.raw"))
        assertFalse(recent.toString().contains("hidden"))
    }

    @Test
    fun `keyguard prevents lock screen wakeups counting and clock rollback never doubles a day`() {
        val window = UsageWindow(start, zone, "host")
        val book = UsageBook()
        val rows = listOf(
            row(1, UsageKind.LOCK), row(2, UsageKind.OFF), row(3, UsageKind.ON),
            row(4, UsageKind.RESUME, "test", tag = game), row(6, UsageKind.END, "test"),
            row(7, UsageKind.UNLOCK),
        )
        window.consume(rows, start + 9000, book)
        assertEquals(3000L, book.days.single().screen)
        assertFalse(window.recent(start + 9000, "alias").containsKey("category"))
        book.add(start, start + 9000, zone, true, false, game)
        assertEquals(3000L, book.days.single().screen)
        assertTrue(book.days.single().totals.isEmpty())
    }

    @Test
    fun `two fresh reads preserve a closed long segment without refreshing its clock`() {
        val window = UsageWindow(start, zone, "host")
        val closed = start + 1_802_000
        window.consume(
            listOf(
                row(1, UsageKind.RESUME, "synthetic", tag = game),
                row(1802, UsageKind.END, "synthetic"),
                row(1803, UsageKind.RESUME, "host"),
            ),
            closed + 2_000, null,
        )
        val first = window.recent(closed + 2_000, "alias")
        window.consume(emptyList(), closed + 32_000, null)
        val second = window.recent(closed + 32_000, "alias")
        assertEquals(first["observed_at"], second["observed_at"])
        assertEquals(closed / 1000, second["observed_at"])
        assertEquals(1801L, second["continuous_seconds"])
        assertEquals("background", second["transition"])
        assertFalse(window.recent(closed + 60_000, "alias").containsKey("continuous_seconds"))
    }

    @Test
    fun `calendar DST actual elapsed seconds mixed zone coverage and retention`() {
        val east = ZoneId.of("America/New_York")
        for ((date, hours) in listOf("2026-03-08" to 23, "2026-11-01" to 25)) {
            val day = LocalDate.parse(date)
            val begin = day.atStartOfDay(east).toInstant().toEpochMilli()
            val until = day.plusDays(1).atStartOfDay(east).toInstant().toEpochMilli()
            val book = UsageBook()
            book.add(begin, until, east, true, true, game)
            assertEquals(hours * 3600_000L, book.days.single().screen)
            assertEquals(1, book.days.single().sessions)
            val summary = book.summary(until, zone, false, "category")
            assertEquals(true, summary["mixed_timezone"])
            assertFalse(summary.toString().contains("猫"))
            book.trim(day.plusDays(35).atStartOfDay(east).toInstant().toEpochMilli(), east)
            assertTrue(book.days.isEmpty())
        }
    }
}
