package com.presencekit.mobile

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import android.widget.FrameLayout
import android.view.Gravity

/** Native expanded bubble avoids a second Flutter engine and its receive lifecycle. */
class MessageBubbleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (MessageBubble.status(this)["enabled"] != true) {
            finish()
            return
        }
        val button = Button(this).apply {
            setText(R.string.bubble_open_chat)
            setOnClickListener {
                startActivity(Intent(this@MessageBubbleActivity, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                    action = MobileNotificationService.openLatestMessageAction
                })
                finish()
            }
        }
        setContentView(FrameLayout(this).apply {
            addView(button, FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER,
            ))
        })
    }
}
