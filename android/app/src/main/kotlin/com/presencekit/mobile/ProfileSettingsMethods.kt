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


internal fun NativeActivityRuntime.dispatchProfileSettingsMethods(call: MethodCall, result: MethodChannel.Result): Boolean {
    val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    when (call.method) {
                    "saveChatAppearance" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val blur = (call.argument<Number>("blur")?.toFloat() ?: 0f)
                            .coerceIn(0f, 24f)
                        val opacity = (call.argument<Number>("opacity")?.toFloat() ?: 0.94f)
                            .coerceIn(0.35f, 1f)
                        val saved = runCatching {
                            if (bytes != null && bytes.isNotEmpty()) {
                                chatBackgroundFile().writeBytes(bytes)
                            } else chatBackgroundFile().delete()
                            if (call.hasArgument("nightBytes")) {
                                val nightBytes = call.argument<ByteArray>("nightBytes")
                                val nightFile = File(filesDir, "chat_background_night.image")
                                if (nightBytes != null && nightBytes.isNotEmpty()) nightFile.writeBytes(nightBytes)
                                else nightFile.delete()
                                prefs.edit().putBoolean("splitChatBackgroundMigrated", true).apply()
                            }
                            prefs.edit()
                                .putFloat("chatBackgroundBlur", blur)
                                .putFloat("chatBubbleOpacity", opacity)
                                .apply()
                            true
                        }.getOrDefault(false)
                        result.success(saved)
                    }
                    "deleteChatAppearance" -> {
                        chatBackgroundFile().delete()
                        File(filesDir, "chat_background_night.image").delete()
                        prefs.edit().putBoolean("splitChatBackgroundMigrated", true).apply()
                        prefs.edit()
                            .remove("chatBackgroundBlur")
                            .remove("chatBubbleOpacity")
                            .apply()
                        result.success(null)
                    }
                    "getDreamBackground" -> result.success(dreamBackgroundFile().let { if (it.exists()) it.readBytes() else null })
                    "saveDreamBackground" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        result.success(runCatching { if (bytes != null) dreamBackgroundFile().writeBytes(bytes); true }.getOrDefault(false))
                    }
                    "deleteDreamBackground" -> { dreamBackgroundFile().delete(); result.success(null) }
                    "getBackgroundNotificationsEnabled" -> {
                        result.success(prefs.getBoolean("backgroundNotificationsEnabled", false))
                    }
                    "syncNotificationSubscriber" -> {
                        RelayLeaseManager.refresh(this, prefs, call.arguments as? Map<*, *>)
                        result.success(null)
                    }
                    "getNotificationBarStatus" -> {
                        if (!NotificationBar.migrate(prefs, false)) {
                            result.error("save_failed", "Notification migration was not saved", null)
                        } else {
                            result.success(NotificationBar.status(this, prefs))
                            if (prefs.getBoolean("notificationBarPowerHint", false)) {
                                prefs.edit().putBoolean("notificationBarPowerHint", false).apply()
                            }
                        }
                    }
                    "setBackgroundNotificationsEnabled" -> {
                        val value = call.argument<Boolean>("value") == true
                        if (!NotificationBar.save(prefs, value)) {
                            result.error("save_failed", "Notification preference was not saved", null)
                            return true
                        }
                        if (!value) {
                            MessageEdgeService.stopIfInactive(this)
                            MessageBubble.configure(this, false, false)
                            NotificationBar.stop(this, prefs)
                        } else {
                            NotificationBar.reconcile(this, prefs, manual = true)
                        }
                        result.success(null)
                    }
                    "startBackgroundNotifications" -> {
                        NotificationBar.reconcile(this, prefs)
                        result.success(null)
                    }
                    "debugBackgroundDelivery" -> {
                        val content = call.argument<String>("content").orEmpty()
                        val behavior = call.argument<String>("behavior").orEmpty()
                        debugBackgroundDelivery(content, behavior)
                        result.success(true)
                    }
                    "stopBackgroundNotifications" -> {
                        stopService(Intent(this, MobileNotificationService::class.java))
                        MobileNotificationService.cancelScheduledFallback(this)
                        result.success(null)
                    }
                    "getMessageEdgeStatus" -> result.success(MessageEdgeService.status(this))
                    "setMessageEdge" -> {
                        val enable = call.argument<Boolean>("enabled") == true
                        if (enable && !canDrawOverlays()) {
                            if (runCatching { requestOverlayPermission() }.isSuccess) result.success(false)
                            else result.error("permission_unavailable", "Overlay permission unavailable", null)
                        } else {
                            result.success(MessageEdgeService.configure(activity, enable))
                        }
                    }
                    "getMessageBubbleStatus" -> result.success(MessageBubble.status(this))
                    "setMessageBubble" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        val quiet = call.argument<Boolean>("quiet") == true
                        if (MessageBubble.configure(this, enabled, quiet)) result.success(null)
                        else result.error("save_failed", "Bubble preference was not saved", null)
                    }
                    "openMessageBubbleSettings" -> {
                        openNotificationSettings()
                        result.success(null)
                    }
                    "areNotificationsEnabled" -> {
                        result.success(areNotificationsEnabled())
                    }
                    "requestNotificationPermission" -> {
                        requestNotificationPermission()
                        openNotificationSettings()
                        result.success(null)
                    }
                    "isBackgroundNotificationServiceRunning" -> {
                        result.success(MobileNotificationService.isServiceRunning)
                    }
                    "getBackgroundNotificationServiceStartError" -> {
                        result.success(prefs.getString("backgroundNotificationServiceStartError", null))
                    }
                    "getFcmPushStatus" -> result.success(FcmPush.status(this))
                    "setFcmPushEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        val changed = !prefs.getBoolean(NotificationBar.MIGRATED, false) && FcmPush.setEnabled(this, enabled, call.argument<String>("charId"))
                        if (!changed) {
                            result.error("push_unavailable", "System message alerts are unavailable", null)
                            return true
                        }
                        if (enabled && !areNotificationsEnabled()) requestNotificationPermission()
                        result.success(null)
                    }
                    "getAmbientSettings" -> result.success(ambientSensors.settings())
                    "sampleAmbient" -> result.success(ambientSensors.sample())
                    "setAmbientEnabled" -> {
                        val kind = call.argument<String>("kind")
                        val enabled = call.argument<Boolean>("enabled")
                        if (kind !in listOf("light", "motion", "usage") || enabled == null) {
                            result.error("INVALID_ARGUMENT", "Invalid ambient setting", null)
                        } else {
                            ambientSensors.setEnabled(requireNotNull(kind), enabled)
                            result.success(null)
                        }
                    }
                    "openUsageAccess" -> {
                        startActivity(Intent(android.provider.Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(null)
                    }
                    "getBackgroundPollStatus" -> {
                        result.success(
                            mapOf(
                                "transport" to NotificationBar.status(this, prefs)["transport"],
                                "lastBackgroundPollAt" to prefs.getLong("lastBackgroundPollAt", 0L),
                                "pendingCount" to MobileDeliveryStateStore.of(prefs).pendingCount(),
                                "pendingLimit" to MobileDeliveryStateStore.PENDING_CAP,
                                "lastDeliveryStage" to prefs.getString("lastDeliveryStage", null),
                                "lastBackgroundError" to
                                    prefs.getString("lastBackgroundError", null),
                            ),
                        )
                    }
                    "consumePendingOpenLatestMessage" -> {
                        val pending = prefs.getBoolean("pendingOpenLatestMessage", false)
                        if (pending) {
                            prefs.edit().remove("pendingOpenLatestMessage").apply()
                        }
                        result.success(pending)
                    }
                    "getRelayConnectionStatus" -> {
                        result.success(
                            mapOf(
                                "connectionStatus" to
                                    prefs.getString("relayConnectionStatus", "unconfigured"),
                                "lastDeliveredAt" to prefs.getLong("lastRelayDeliveredAt", 0L),
                                "lastHeartbeatAt" to prefs.getLong("lastRelayHeartbeatAt", 0L),
                                "lastError" to prefs.getString("lastRelayError", null),
                            ),
                        )
                    }
                    "getLastOverlayError" -> {
                        result.success(
                            mapOf(
                                "lastOverlayError" to prefs.getString("lastOverlayError", null),
                                "lastOverlayErrorAt" to prefs.getLong("lastOverlayErrorAt", 0L),
                            ),
                        )
                    }
                    "getNotificationGateStatus" -> {
                        result.success(
                            mapOf(
                                "suppressedCount" to
                                    prefs.getInt("suppressedMessageNotifications", 0),
                                "lastSuppressReason" to
                                    prefs.getString("lastNotificationSuppressReason", null),
                                "testModeEnabled" to
                                    prefs.getBoolean("notificationTestMode", false),
                            ),
                        )
                    }
                    "setNotificationTestMode" -> {
                        val value = call.argument<Boolean>("value") ?: false
                        prefs.edit().putBoolean("notificationTestMode", value).apply()
                        result.success(null)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        result.success(isIgnoringBatteryOptimizations())
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        requestIgnoreBatteryOptimizations()
                        result.success(null)
                    }
                    "canDrawOverlays" -> {
                        result.success(canDrawOverlays())
                    }
                    "requestOverlayPermission" -> {
                        requestOverlayPermission()
                        result.success(null)
                    }
                    "showFloatingBubble" -> {
                        if (!canDrawOverlays()) {
                            requestOverlayPermission()
                            result.success(false)
                        } else {
                            startService(Intent(this, FloatingBubbleService::class.java))
                            result.success(true)
                        }
                    }
                    "showOrderBubble" -> {
                        if (!canDrawOverlays()) {
                            requestOverlayPermission()
                            result.success(false)
                        } else {
                            val target = call.argument<String>("target").orEmpty().ifBlank { "meituan" }
                            startService(
                                Intent(this, FloatingBubbleService::class.java).apply {
                                    putExtra("mode", "order")
                                    putExtra("target", target)
                                },
                            )
                            result.success(true)
                        }
                    }

        else -> return false
    }
    return true
}
