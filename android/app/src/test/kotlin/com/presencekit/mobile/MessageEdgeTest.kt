package com.presencekit.mobile

import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Looper
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import org.robolectric.shadow.api.Shadow
import org.robolectric.shadows.ShadowWindowManagerImpl
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowSettings

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class MessageEdgeTest {
    private val context get() = RuntimeEnvironment.getApplication()
    private val prefs get() = context.getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    private fun consent() {
        ShadowSettings.setCanDrawOverlays(true)
        prefs.edit().putBoolean("backgroundNotificationsEnabled", true)
            .putBoolean("messageEdgeEnabled", true).commit()
    }

    @After
    fun reset() {
        ShadowSettings.setCanDrawOverlays(false)
        prefs.edit().clear().commit()
    }

    @Test
    fun noConsentOrPermissionMeansNoWindow() {
        val controller = Robolectric.buildService(MessageEdgeService::class.java).create()
        val service = controller.get()
        ShadowSettings.setCanDrawOverlays(true)
        assertEquals(Service.START_NOT_STICKY, service.onStartCommand(null, 0, 1))
        consent()
        ShadowSettings.setCanDrawOverlays(false)
        assertEquals(Service.START_NOT_STICKY, service.onStartCommand(null, 0, 2))
        assertFalse(MessageEdgeService.status(context).getValue("running"))
        controller.destroy()
    }

    @Test
    fun oneWindowNativeStopAndRestore() {
        consent()
        val controller = Robolectric.buildService(MessageEdgeService::class.java).create()
        val service = controller.get()
        assertEquals(Service.START_STICKY, service.onStartCommand(Intent(), 0, 1))
        shadowOf(Looper.getMainLooper()).idle()
        val manager = context.getSystemService(NotificationManager::class.java)
        val notification = manager.activeNotifications.single { it.id == 26001 }.notification
        assertTrue(MessageEdgeService.status(context).getValue("running"))
        assertEquals(Service.START_STICKY, service.onStartCommand(null, 0, 2))
        assertEquals(1, manager.activeNotifications.count { it.id == 26001 })
        val relay = Robolectric.buildService(MobileNotificationService::class.java).create()
        relay.get().deliverBackgroundMessage(null, "first line\nprivate", null, null)
        shadowOf(Looper.getMainLooper()).idle()
        assertTrue(manager.activeNotifications.any { it.id in 20000..20999 })
        assertFalse(manager.activeNotifications.any { it.id == MessageBubble.ID })
        relay.destroy()
        controller.destroy()
        assertFalse(MessageEdgeService.status(context).getValue("running"))
        assertTrue(MessageEdgeService.isSelected(context))
        val after = Robolectric.buildService(MessageEdgeService::class.java).create()
        assertEquals(Service.START_STICKY, after.get().onStartCommand(null, 0, 1))
        val stop = shadowOf(notification.actions.single().actionIntent).savedIntent
        assertEquals(Service.START_NOT_STICKY, after.get().onStartCommand(stop, 0, 2))
        assertFalse(MessageEdgeService.isSelected(context))
        after.destroy()
        assertFalse(manager.activeNotifications.any { it.id == 26001 })
    }

    @Test
    fun visibleBallReceivesFcmOnceDragsAndOpensInbox() {
        consent()
        prefs.edit().putBoolean("backgroundNotificationsEnabled", false)
            .putBoolean("fcmEnabled", true)
            .putString("fcmInstallation", "example")
            .putLong("fcmGeneration", 42L).commit()
        val controller = Robolectric.buildService(MessageEdgeService::class.java).create()
        val service = controller.get()
        assertEquals(Service.START_STICKY, service.onStartCommand(Intent(), 0, 1))
        val main = shadowOf(Looper.getMainLooper())
        main.idle()
        val windows = Shadow.extract<ShadowWindowManagerImpl>(service.getSystemService(WindowManager::class.java))
        val ball = windows.views.single() as ViewGroup
        val dot = ball.getChildAt(1)
        assertEquals(View.GONE, dot.visibility)
        val wake = mapOf(
            "type" to "new_message", "message_id" to "pk22-fcm",
            "seq" to "1", "installation_id" to "example", "generation" to "42",
        )
        assertTrue(FcmPush.notifyIfEligible(context, wake) != null)
        main.idle()
        assertEquals(View.VISIBLE, dot.visibility)
        assertTrue(FcmPush.notifyIfEligible(context, wake) == null)
        val notificationManager = context.getSystemService(NotificationManager::class.java)
        assertEquals(1, notificationManager.activeNotifications.count { it.tag == "pk22-fcm" })
        fun touch(action: Int, x: Float) {
            val event = MotionEvent.obtain(0, 0, action, x, 40f, 0)
            ball.dispatchTouchEvent(event)
            event.recycle()
        }
        touch(MotionEvent.ACTION_DOWN, 1600f)
        touch(MotionEvent.ACTION_MOVE, 0f)
        touch(MotionEvent.ACTION_UP, 0f)
        assertFalse(prefs.getBoolean("messageEdgeRight", true))
        assertTrue(shadowOf(context).peekNextStartedActivity() == null)
        touch(MotionEvent.ACTION_DOWN, 8f)
        touch(MotionEvent.ACTION_UP, 8f)
        assertEquals(MobileNotificationService.openLatestMessageAction, shadowOf(context).nextStartedActivity.action)
        controller.destroy()
        assertTrue(windows.views.isEmpty())
    }

    @Test
    fun hideExistingAndNewWindowsUntilLastActivityStops() {
        consent()
        val edge = Robolectric.buildService(MessageEdgeService::class.java).create()
        edge.get().onStartCommand(Intent(), 0, 1)
        val windows = Shadow.extract<ShadowWindowManagerImpl>(edge.get().getSystemService(WindowManager::class.java))
        val ball = windows.views.single()
        assertEquals(View.VISIBLE, ball.visibility)
        OverlayVisibility.activityStarted()
        assertEquals(View.GONE, ball.visibility)
        val chat = Robolectric.buildService(FloatingBubbleService::class.java).create()
        chat.get().onStartCommand(Intent(), 0, 1)
        val bubble = windows.views.single { it !== ball }
        assertEquals(View.GONE, bubble.visibility)
        OverlayVisibility.activityStarted()
        OverlayVisibility.activityStopped()
        assertEquals(View.GONE, ball.visibility)
        OverlayVisibility.activityStopped()
        assertEquals(View.VISIBLE, ball.visibility)
        assertEquals(View.VISIBLE, bubble.visibility)
        OverlayVisibility.activityStarted()
        chat.destroy()
        edge.destroy()
        OverlayVisibility.activityStopped()
        shadowOf(Looper.getMainLooper()).idle()
        assertTrue(windows.views.isEmpty())
    }

    @Test
    fun receptionOffRetiresButtonWithoutGrantingAnything() {
        consent()
        prefs.edit().putBoolean("backgroundNotificationsEnabled", false).commit()
        MessageEdgeService.stopIfInactive(context)
        assertFalse(MessageEdgeService.isSelected(context))
        assertFalse(prefs.getBoolean("screenContextUploadEnabled", false))
    }
}
