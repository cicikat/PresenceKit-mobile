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


internal fun NativeActivityRuntime.dispatchCapabilitySettingsMethods(call: MethodCall, result: MethodChannel.Result): Boolean {
    val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    when (call.method) {
                    "hideFloatingBubble" -> {
                        stopService(Intent(this, FloatingBubbleService::class.java))
                        result.success(null)
                    }
                    "isDeviceAdminActive" -> {
                        result.success(isDeviceAdminActive())
                    }
                    "requestDeviceAdmin" -> {
                        requestDeviceAdmin()
                        result.success(null)
                    }
                    "lockScreen" -> {
                        if (isDeviceAdminActive()) {
                            val manager = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
                            manager.lockNow()
                            result.success(true)
                        } else {
                            requestDeviceAdmin()
                            result.success(false)
                        }
                    }
                    "isAccessibilityServiceEnabled" -> {
                        result.success(isAccessibilityServiceEnabled())
                    }
                    "captureScreenContext" -> {
                        val scheduled = CompanionAccessibilityService.captureScreenContextForDebug {
                            snapshot -> result.success(snapshot)
                        }
                        if (!scheduled) {
                            result.success(null)
                        }
                    }
                    "captureScreenContextForUpload" -> {
                        val scheduled = CompanionAccessibilityService.captureScreenContextForUpload {
                            snapshot -> result.success(snapshot)
                        }
                        if (!scheduled) {
                            result.success(null)
                        }
                    }
                    "requestAccessibilityPermission" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }
                    "openShoppingApp" -> {
                        val target = call.argument<String>("target").orEmpty()
                        result.success(openShoppingApp(target))
                    }
                    "isAllowedBaseUrl" -> {
                        val value = call.argument<String>("value").orEmpty()
                        result.success(BackendSecurityPolicy.isAllowedBaseUrl(value, prefs))
                    }
                    "normalizeOrigin" -> {
                        val value = call.argument<String>("value").orEmpty()
                        result.success(BackendSecurityPolicy.normalizeOrigin(value))
                    }
                    "isConfirmablePrivateCleartextOrigin" -> {
                        val value = call.argument<String>("value").orEmpty()
                        result.success(BackendSecurityPolicy.isConfirmablePrivateCleartextOrigin(value))
                    }
                    "getRelayBaseUrl" -> {
                        result.success(BackendSecurityPolicy.relayBaseUrl(prefs))
                    }
                    "setRelayBaseUrl" -> {
                        val value = call.argument<String>("value").orEmpty()
                        if (value.isBlank()) {
                            prefs.edit().remove(BackendSecurityPolicy.RELAY_BASE_URL_KEY).apply()
                            result.success(null)
                        } else if (BackendSecurityPolicy.isAllowedRelayUrl(value, prefs)) {
                            prefs.edit().putString(BackendSecurityPolicy.RELAY_BASE_URL_KEY, value).apply()
                            result.success(null)
                        } else {
                            result.error("untrusted_relay", "Relay URL is not trusted", null)
                        }
                    }
                    "getRelayToken" -> {
                        result.success(BackendSecurityPolicy.relayToken(this, prefs))
                    }
                    "setRelayToken" -> {
                        val value = call.argument<String>("value").orEmpty().trim()
                        if (BackendSecurityPolicy.replaceRelayToken(this, prefs, value)) result.success(null)
                        else result.error("credential_write_failed", "Could not securely save credential", null)
                    }
                    "getRelayTopic" -> {
                        result.success(BackendSecurityPolicy.relayTopic(prefs))
                    }
                    "setRelayTopic" -> {
                        val value = call.argument<String>("value").orEmpty().trim()
                        if (value.isBlank()) {
                            prefs.edit().remove(BackendSecurityPolicy.RELAY_TOPIC_KEY).apply()
                        } else {
                            prefs.edit().putString(BackendSecurityPolicy.RELAY_TOPIC_KEY, value).apply()
                        }
                        result.success(null)
                    }
                    // ── W9：语音输入 ──────────────────────────────────────────────
                    "hasRecordAudioPermission" -> {
                        result.success(
                            checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
                                PackageManager.PERMISSION_GRANTED,
                        )
                    }
                    "requestRecordAudioPermission" -> {
                        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 2402)
                        result.success(null)
                    }
                    "startVoiceRecording" -> {
                        result.success(voiceRecorder.start())
                    }
                    "stopVoiceRecording" -> {
                        result.success(voiceRecorder.stop())
                    }
                    "cancelVoiceRecording" -> {
                        voiceRecorder.cancel()
                        result.success(null)
                    }
                    "getStickerEnabled" -> result.success(prefs.getBoolean("stickerEnabled", false))
                    "setStickerEnabled" -> {
                        prefs.edit().putBoolean("stickerEnabled", call.argument<Boolean>("value") ?: false).apply()
                        result.success(null)
                    }
                    "getAutoPlayVoice" -> result.success(prefs.getBoolean("autoPlayVoice", false))
                    "setAutoPlayVoice" -> {
                        prefs.edit().putBoolean("autoPlayVoice", call.argument<Boolean>("value") ?: false).apply()
                        result.success(null)
                    }
                    "saveChatImage", "exportArtifactBytes" -> {
                        val imageOnly = call.method == "saveChatImage"
                        val bytes = call.argument<ByteArray>("bytes")
                        val mime = call.argument<String>("mime").orEmpty()
                        if (pendingThemeExport != null || bytes == null || bytes.size > 25 * 1024 * 1024 || (imageOnly && (bytes.isEmpty() || mime !in setOf("image/png", "image/jpeg", "image/webp")))) {
                            result.success(false)
                        } else {
                            pendingThemeExport = result
                            pendingImageExport = bytes
                            try {
                                activity.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = if (mime.matches(Regex("[a-zA-Z0-9.+-]+/[a-zA-Z0-9.+-]+"))) mime else "application/octet-stream"
                                    putExtra(Intent.EXTRA_TITLE, File(call.argument<String>("name") ?: "generated.png").name)
                                }, exportThemeRequest)
                            } catch (_: Exception) {
                                pendingThemeExport = null
                                pendingImageExport = null
                                result.success(false)
                            }
                        }
                    }
                    "exportThemeJson" -> {
                        val json = call.argument<String>("json").orEmpty()
                        if (pendingThemeExport != null || json.length > 262144) {
                            result.success(false)
                        } else {
                            pendingThemeExport = result
                            pendingThemeJson = json
                            try {
                                activity.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = call.argument<String>("mime") ?: "application/json"
                                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "theme.mobile-theme.json")
                                }, exportThemeRequest)
                            } catch (_: Exception) {
                                pendingThemeExport = null
                                pendingThemeJson = null
                                result.success(false)
                            }
                        }
                    }
                    "localPresentationDirectory" -> result.success(File(filesDir, "presentation").absolutePath)
                    "getAppearancePrefs" -> {
                        result.success(
                            mapOf(
                                "infoStrip" to prefs.getBoolean("infoStrip", true),
                                "dreamNarrationSize" to prefs.getFloat("dreamNarrationSize", 16f).toDouble(),
                                "dreamChatSize" to prefs.getFloat("dreamChatSize", 16f).toDouble(),
                                "dreamDescriptionOpacity" to prefs.getFloat("dreamDescriptionOpacity", .65f).toDouble(),
                                "dreamActionSize" to prefs.getFloat("dreamActionSize", 16f).toDouble(),
                                "dreamNarrationColor" to if (prefs.contains("dreamNarrationColor")) prefs.getLong("dreamNarrationColor", 0L) else null,
                                "dreamChatColor" to if (prefs.contains("dreamChatColor")) prefs.getLong("dreamChatColor", 0L) else null,
                                "dreamActionColor" to if (prefs.contains("dreamActionColor")) prefs.getLong("dreamActionColor", 0L) else null,
                                "showToolActivity" to prefs.getBoolean("showToolActivity", true),
                                "showReasoning" to prefs.getBoolean("showReasoning", true),
                                "expandReasoning" to prefs.getBoolean("expandReasoning", false),
                                "calendarPalette" to prefs.getString("calendarPalette", "jade"),
                                "reasoningOpacity" to prefs.getFloat("reasoningOpacity", 0.85f).toDouble(),
                                "fontSize" to prefs.getFloat("fontSize", 16f).toDouble(),
                                "showYouAvatar" to prefs.getBoolean("showYouAvatar", false),
                                "showChatTime" to prefs.getBoolean("showChatTime", true),
                                "nightSilent" to prefs.getBoolean("nightSilent", true),
                            ),
                        )
                    }

        else -> return false
    }
    return true
}
