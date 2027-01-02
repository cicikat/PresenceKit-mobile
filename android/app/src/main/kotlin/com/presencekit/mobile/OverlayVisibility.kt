package com.presencekit.mobile

import android.view.View

internal object OverlayVisibility {
    private val windows = mutableSetOf<View>()
    private var startedActivities = 0

    fun activityStarted() {
        if (++startedActivities == 1) windows.forEach { it.visibility = View.GONE }
    }

    fun activityStopped() {
        if (--startedActivities == 0) windows.forEach { it.visibility = View.VISIBLE }
    }

    fun register(view: View) {
        view.visibility = if (startedActivities > 0) View.GONE else View.VISIBLE
        windows.add(view)
    }

    fun unregister(view: View) {
        windows.remove(view)
    }
}