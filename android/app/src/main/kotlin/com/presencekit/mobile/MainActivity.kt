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

class MainActivity : FlutterActivity() {
    private val runtime by lazy { NativeActivityRuntime(this) }
    private var phoneUsage: PhoneUsageBridge? = null
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        runtime.recordNotificationOpen(intent)
        runtime.enterFullscreen()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        runtime.recordNotificationOpen(intent)
    }

    override fun onResume() {
        super.onResume()
        FcmPush.foreground = true
        MessageEdgeService.onVisible(this)
        FcmPush.refresh(this)
        runtime.ambientSensors.refresh(true)
        phoneUsage?.foreground(true)
        val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("mobileAppInForeground", true).apply()
        stopService(Intent(this, MobileNotificationService::class.java))
        MobileNotificationService.cancelScheduledFallback(this)
        prefs.edit().putBoolean("backgroundNotificationServiceRunning", false).apply()
        runtime.enterFullscreen()
    }

    override fun onPause() {
        phoneUsage?.foreground(false)
        runtime.ambientSensors.refresh(false)
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        phoneUsage?.dispose()
        phoneUsage = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStop() {
        super.onStop()
        FcmPush.foreground = false
        val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("mobileAppInForeground", false).apply()
        val backendBaseUrl = prefs.getString("backendBaseUrl", null)?.trim().orEmpty()
            .ifEmpty { "http://127.0.0.1:8080" }
        if (!FcmPush.enabled(prefs) && prefs.getBoolean("backgroundNotificationsEnabled", false) &&
            BackendSecurityPolicy.adminToken(this, prefs).isNotBlank() &&
            BackendSecurityPolicy.isAllowedBaseUrl(backendBaseUrl, prefs)
        ) {
            runtime.startMobileNotificationService()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        FcmPush.refresh(this)
        // Flutter notification settings re-read the native consent on resume;
        // denying system permission does not erase the saved reception choice.
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        phoneUsage = PhoneUsageBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        LifeRecordsBridge.register(this, flutterEngine.dartExecutor.binaryMessenger)
        ScreenObservationClient.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MobileNetworkObserver.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, runtime.settingsChannel)
            .setMethodCallHandler(runtime::handleSettingsMethodCall)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            runtime.enterFullscreen()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        runtime.handleActivityResult(requestCode, resultCode, data)
    }
    internal fun handleSettingsMethodCallForTesting(method: String, arguments: Map<String, Any?>, result: MethodChannel.Result) =
        runtime.handleSettingsMethodCall(MethodCall(method, arguments), result)
}
