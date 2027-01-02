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
        val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        RelayLeaseManager.prepare(this, prefs)
        NotificationBar.detectKilled(this, prefs)
        NotificationBar.migrate(prefs, NotificationBar.fresh(this, prefs))
        runtime.recordNotificationOpen(intent)
        runtime.enterFullscreen()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        runtime.recordNotificationOpen(intent)
    }

    override fun onStart() {
        super.onStart()
        OverlayVisibility.activityStarted()
    }

    override fun onResume() {
        super.onResume()
        FcmPush.foreground = true
        runtime.ambientSensors.refresh(true)
        phoneUsage?.foreground(true)
        val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("mobileAppInForeground", true).apply()
        if (NotificationBar.migrate(prefs, false)) NotificationBar.reconcile(runtime, prefs)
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
        OverlayVisibility.activityStopped()
        FcmPush.foreground = false
        val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("mobileAppInForeground", false).apply()
        // A background transition never starts a new foreground service.
        MobileNotificationService.instance?.background()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 2401) {
            NotificationBar.reconcile(runtime, getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE))
        }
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
