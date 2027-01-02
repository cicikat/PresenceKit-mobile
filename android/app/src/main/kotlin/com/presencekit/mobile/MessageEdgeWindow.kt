package com.presencekit.mobile

import android.animation.ValueAnimator
import android.app.NotificationManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import kotlin.math.abs
import kotlin.math.roundToInt

internal class MessageEdgeWindow(
    private val context: Context,
    private val prefs: SharedPreferences,
    open: () -> Unit,
    private val failed: () -> Unit,
) {
    private val wm = context.getSystemService(WindowManager::class.java)
    private val size = dp(48)
    private val params = WindowManager.LayoutParams(
        size, size, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        title = "PresenceKit inbox"
    }
    private val badge = View(context).apply {
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.rgb(255, 213, 126))
            setStroke(dp(1), Color.rgb(34, 63, 56))
        }
        visibility = View.GONE
    }
    private val ring = GradientDrawable().apply {
        shape = GradientDrawable.OVAL
        setColor(Color.rgb(35, 68, 56))
    }
    private val button = FrameLayout(context).apply {
        contentDescription = context.getString(R.string.edge_open)
        val icon = ImageView(context).apply {
            background = ring
            setPadding(dp(10), dp(10), dp(10), dp(10))
            setImageResource(android.R.drawable.ic_dialog_email)
            setColorFilter(Color.rgb(246, 237, 217))
        }
        addView(icon, FrameLayout.LayoutParams(dp(40), dp(40), Gravity.CENTER))
        addView(badge, FrameLayout.LayoutParams(dp(12), dp(12), Gravity.TOP or Gravity.END).apply {
            topMargin = dp(3)
            marginEnd = dp(3)
        })
        setOnClickListener { open() }
    }
    val attached get() = button.isAttachedToWindow
    private var maxX = 0
    private var maxY = 0
    private var downX = 0f
    private var downY = 0f
    private var startX = 0
    private var startY = 0
    private var moved = false
    private val slop = ViewConfiguration.get(context).scaledTouchSlop

    private fun dp(value: Int) = (context.resources.displayMetrics.density * value).roundToInt()

    fun attach() {
        clear()
        position()
        button.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX
                    downY = event.rawY
                    startX = params.x
                    startY = params.y
                    moved = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    if (abs(dx) > slop || abs(dy) > slop) moved = true
                    if (moved) {
                        params.x = (startX + dx.roundToInt()).coerceIn(0, maxX)
                        params.y = (startY + dy.roundToInt()).coerceIn(0, maxY)
                        update()
                    }
                }
                MotionEvent.ACTION_UP -> if (!moved) {
                    view.performClick()
                } else {
                    prefs.edit()
                        .putBoolean("messageEdgeRight", params.x >= maxX / 2)
                        .putFloat("messageEdgeY", params.y.toFloat() / maxY.coerceAtLeast(1))
                        .apply()
                    reposition()
                }
                MotionEvent.ACTION_CANCEL -> reposition()
            }
            true
        }
        OverlayVisibility.register(button)
        wm.addView(button, params)
    }

    private fun position() {
        val metrics = context.resources.displayMetrics
        maxX = (metrics.widthPixels - size).coerceAtLeast(0)
        maxY = (metrics.heightPixels - size - dp(48)).coerceAtLeast(0)
        params.x = if (prefs.getBoolean("messageEdgeRight", true)) maxX else 0
        params.y = (maxY * prefs.getFloat("messageEdgeY", .48f)).roundToInt().coerceIn(0, maxY)
    }

    private fun update() {
        runCatching { wm.updateViewLayout(button, params) }.onFailure { failed() }
    }

    fun reposition() {
        position()
        update()
    }

    fun alert() {
        if (!attached || button.visibility != View.VISIBLE) return
        badge.visibility = View.VISIBLE
        ring.setStroke(dp(3), Color.rgb(255, 216, 140))
        val manager = context.getSystemService(NotificationManager::class.java)
        if (manager.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL ||
            Build.VERSION.SDK_INT < 26 || !ValueAnimator.areAnimatorsEnabled() ||
            (manager.getNotificationChannel(NotificationChannels.MESSAGE_ID)?.importance ?: NotificationManager.IMPORTANCE_DEFAULT) <
            NotificationManager.IMPORTANCE_DEFAULT
        ) return
        button.animate().cancel()
        button.rotation = -9f
        button.animate().rotation(9f).setDuration(110L).withEndAction {
            button.animate().rotation(0f).setDuration(130L).start()
        }.start()
    }

    fun clear() {
        button.animate().cancel()
        button.rotation = 0f
        badge.visibility = View.GONE
        ring.setStroke(dp(1), Color.rgb(135, 171, 155))
    }

    fun detach() {
        OverlayVisibility.unregister(button)
        button.animate().cancel()
        runCatching { wm.removeViewImmediate(button) }
    }
}
