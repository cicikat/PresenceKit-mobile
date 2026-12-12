package com.presencekit.mobile

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.os.Process
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class AndroidUsageSourceTest {
    @Suppress("DEPRECATION")
    @Test
    fun `real usage events gateway requires access and hides sensitive and invisible packages`() {
        val context: Context = RuntimeEnvironment.getApplication()
        val ops = shadowOf(context.getSystemService(AppOpsManager::class.java))
        val platform = shadowOf(context.getSystemService(UsageStatsManager::class.java))
        fun access(mode: Int) = ops.setMode(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName, mode)
        val source = AndroidUsageSource(context)
        val profile = UsageProfile(consent = UsageConsent(enabled = true, review = true, detail = "alias"))
        val start = System.currentTimeMillis() - 70_000
        access(AppOpsManager.MODE_IGNORED)
        assertNull(source.rows(start, start + 30_000, profile))
        access(AppOpsManager.MODE_ALLOWED)
        for ((index, pkg) in listOf("test.player", "test.bank", "test.missing").withIndex()) {
            if (index < 2) {
                val info = PackageInfo().apply {
                    packageName = pkg
                    applicationInfo = ApplicationInfo().apply {
                        packageName = pkg
                        category = ApplicationInfo.CATEGORY_GAME
                        nonLocalizedLabel = "Mock game"
                    }
                }
                shadowOf(context.packageManager).installPackage(info)
            }
            platform.addEvent(pkg, start + 10_000L * index + 1000, UsageEvents.Event.MOVE_TO_FOREGROUND)
            platform.addEvent(pkg, start + 10_000L * index + 6000, UsageEvents.Event.MOVE_TO_BACKGROUND)
        }
        val rows = requireNotNull(source.rows(start, start + 30_000, profile))
        assertEquals(6, rows.size)
        assertEquals("games", rows[0].tag?.category)
        assertNull(rows[2].tag)
        assertNull(rows[4].tag)
        val app = source.choices().single()
        assertEquals("Mock game", app["label"])
        assertFalse(app.toString().contains("test.player"))
        profile.configure(profile.consent.copy(aliases = mapOf(app.getValue("id") to "小猫游戏")))
        val selected = requireNotNull(source.rows(start, start + 10_000, profile))
        val window = UsageWindow(start, java.time.ZoneId.of("Asia/Shanghai"), context.packageName)
        window.consume(selected, start + 10_000, null)
        val summary = window.recent(start + 10_000, "alias")
        assertEquals("小猫游戏", summary["alias"])
        assertFalse(summary.toString().contains("Mock game"))
        val ordinary = PackageInfo().apply {
            packageName = "fixture.unspecified"
            applicationInfo = ApplicationInfo().apply {
                packageName = "fixture.unspecified"
                category = ApplicationInfo.CATEGORY_UNDEFINED
                nonLocalizedLabel = "Unclassified"
            }
        }
        shadowOf(context.packageManager).installPackage(ordinary)
        platform.addEvent(ordinary.packageName, start + 35_000, UsageEvents.Event.MOVE_TO_FOREGROUND)
        val fallback = requireNotNull(source.rows(start + 31_000, start + 36_000, profile))
        assertEquals("other", fallback.single().tag?.category)
        assertNull(fallback.single().tag?.alias)
        assertEquals("Unclassified", source.choices().last()["label"])
        source.forget()
        assertTrue(source.choices().isEmpty())
    }
}
