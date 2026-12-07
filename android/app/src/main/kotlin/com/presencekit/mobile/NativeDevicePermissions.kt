package com.presencekit.mobile

import android.Manifest
import android.app.NotificationManager
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.OpenableColumns
import android.provider.Settings
import android.text.TextUtils
import android.util.Log
import android.util.Base64
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import org.json.JSONObject



    internal fun NativeActivityRuntime.recordNotificationOpen(intent: Intent?) {
        if (intent?.action != MobileNotificationService.openLatestMessageAction) return
        getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean("pendingOpenLatestMessage", true)
            .apply()
    }

    internal fun NativeActivityRuntime.enterFullscreen() {
        activity.window.statusBarColor = Color.TRANSPARENT
        activity.window.navigationBarColor = Color.TRANSPARENT
        activity.window.setFlags(
            WindowManager.LayoutParams.FLAG_FULLSCREEN,
            WindowManager.LayoutParams.FLAG_FULLSCREEN,
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val attrs = activity.window.attributes
            attrs.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            activity.window.attributes = attrs
        }

        @Suppress("DEPRECATION")
        activity.window.decorView.systemUiVisibility =
            View.SYSTEM_UI_FLAG_FULLSCREEN or
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.window.insetsController?.let { controller ->
                controller.hide(WindowInsets.Type.statusBars())
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        }
    }

    internal fun NativeActivityRuntime.startMobileNotificationService() {
        val intent = Intent(this, MobileNotificationService::class.java)
        val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            prefs.edit().remove("backgroundNotificationServiceStartError").apply()
        } catch (error: Exception) {
            val detail = error.message?.trim().orEmpty()
            val reason = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                error.javaClass.simpleName == "ForegroundServiceStartNotAllowedException"
            ) {
                "\u7cfb\u7edf\u4e0d\u5141\u8bb8\u5e94\u7528\u4ece\u540e\u53f0\u542f\u52a8\u524d\u53f0\u670d\u52a1"
            } else {
                "\u542f\u52a8\u540e\u53f0\u901a\u77e5\u670d\u52a1\u5931\u8d25"
            }
            val readableError = if (detail.isBlank()) {
                "$reason (${error.javaClass.simpleName})"
            } else {
                "$reason: $detail"
            }
            prefs.edit()
                .putBoolean("backgroundNotificationServiceRunning", false)
                .putString("backgroundNotificationServiceStartError", readableError)
                .apply()
            Log.e(tag, readableError, error)
        }
    }

    internal fun NativeActivityRuntime.shouldRunRelayService(prefs: android.content.SharedPreferences): Boolean {
        val relayBaseUrl = BackendSecurityPolicy.relayBaseUrl(prefs) ?: return false
        return prefs.getBoolean("backgroundNotificationsEnabled", false) &&
            BackendSecurityPolicy.adminToken(this, prefs).isNotBlank() &&
            BackendSecurityPolicy.relayTopic(prefs) != null &&
            BackendSecurityPolicy.isAllowedRelayUrl(relayBaseUrl, prefs)
    }

    internal fun NativeActivityRuntime.debugBackgroundDelivery(content: String, behavior: String) {
        val intent = Intent(this, MobileNotificationService::class.java).apply {
            putExtra("debugDeliveryContent", content.ifBlank { "\u6211\u5728\u8fd9\u513f\u3002" })
            if (behavior.isNotBlank()) {
                putExtra("debugDeliveryBehavior", behavior)
            }
        }
        startService(intent)
    }

    internal fun NativeActivityRuntime.requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2401)
        }
    }

    internal fun NativeActivityRuntime.areNotificationsEnabled(): Boolean =
        NotificationChannels.canShowMessages(this)

    internal fun NativeActivityRuntime.openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
        }
        runCatching { startActivity(intent) }
    }

    internal fun NativeActivityRuntime.isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val manager = getSystemService(PowerManager::class.java)
        return manager.isIgnoringBatteryOptimizations(packageName)
    }

    internal fun NativeActivityRuntime.requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            isIgnoringBatteryOptimizations()
        ) {
            return
        }
        val requestIntent = Intent(
            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Uri.parse("package:$packageName"),
        )
        runCatching {
            startActivity(requestIntent)
        }.onFailure { error ->
            Log.w(tag, "direct battery optimization exemption request unavailable", error)
            runCatching {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            }.onFailure { fallbackError ->
                Log.e(tag, "battery optimization settings unavailable", fallbackError)
            }
        }
    }

    internal fun NativeActivityRuntime.canDrawOverlays(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
    }

    internal fun NativeActivityRuntime.requestOverlayPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)) return
        startActivity(
            Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName"),
            ),
        )
    }

    internal fun NativeActivityRuntime.adminComponent(): ComponentName {
        return ComponentName(this, YexuanDeviceAdminReceiver::class.java)
    }

    internal fun NativeActivityRuntime.isDeviceAdminActive(): Boolean {
        val manager = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        return manager.isAdminActive(adminComponent())
    }

    internal fun NativeActivityRuntime.requestDeviceAdmin() {
        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
            putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, adminComponent())
            putExtra(
                DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                "\u53ea\u6709\u5728\u4f60\u786e\u8ba4\u540e\uff0c\u624d\u4f1a\u8c03\u7528\u7cfb\u7edf\u9501\u5c4f\u3002",
            )
        }
        startActivity(intent)
    }

    internal fun NativeActivityRuntime.isAccessibilityServiceEnabled(): Boolean {
        val expected = ComponentName(this, accessibilityComponentClass).flattenToString()
        val enabled = Settings.Secure.getInt(
            contentResolver,
            Settings.Secure.ACCESSIBILITY_ENABLED,
            0,
        )
        if (enabled != 1) return false

        val services = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(services)
        for (service in splitter) {
            if (service.equals(expected, ignoreCase = true)) {
                return true
            }
        }
        return false
    }

    internal fun NativeActivityRuntime.openShoppingApp(target: String): Boolean {
        val packages = when (target) {
            "meituan" -> listOf("com.sankuai.meituan", "com.meituan.android.waimai")
            "taobao" -> listOf("com.taobao.taobao")
            else -> emptyList()
        }
        for (packageName in packages) {
            val intent = packageManager.getLaunchIntentForPackage(packageName)
            if (intent != null) {
                CompanionAccessibilityService.requestOpenCart(target)
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                return true
            }
        }
        return false
    }
