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


internal fun NativeActivityRuntime.dispatchConnectionSettingsMethods(call: MethodCall, result: MethodChannel.Result): Boolean {
    val prefs = getSharedPreferences(BackendSecurityPolicy.PREFS_NAME, Context.MODE_PRIVATE)
    when (call.method) {
                    "getAppLanguage" -> {
                        result.success(prefs.getString("appLanguage", null))
                    }
                    "setAppLanguage" -> {
                        val value = call.argument<String>("value").orEmpty()
                        if (value in setOf("system", "zh-CN", "en-US")) {
                            prefs.edit().putString("appLanguage", value).apply()
                            result.success(null)
                        } else {
                            result.error("invalid_language", "Unsupported app language", null)
                        }
                    }
                    "getBackendBaseUrl" -> {
                        result.success(prefs.getString("backendBaseUrl", null))
                    }
                    "setBackendBaseUrl" -> {
                        val value = call.argument<String>("value").orEmpty()
                        if (BackendSecurityPolicy.isAllowedBaseUrl(value, prefs)) {
                            val previous = BackendSecurityPolicy.originFor(
                                prefs.getString("backendBaseUrl", null).orEmpty(),
                            )
                            val next = BackendSecurityPolicy.originFor(value)
                            if (previous != next && FcmPush.enabled(prefs)) FcmPush.disconnect(this)
                            prefs.edit().putString("backendBaseUrl", value).apply()
                            if (previous != next) {
                                RelayLeaseManager.clear()
                                NotificationBar.reconcile(this, prefs)
                                MobileDeliveryStateStore.of(prefs).clearCursorForScopeChange()
                            }
                            result.success(null)
                        } else {
                            result.error("untrusted_backend", "Backend URL is not trusted", null)
                        }
                    }
                    "getAdminToken" -> {
                        result.success(BackendSecurityPolicy.adminToken(this, prefs).ifBlank { null })
                    }
                    "setAdminToken" -> {
                        val value = call.argument<String>("value").orEmpty().trim()
                        val previous = BackendSecurityPolicy.adminToken(this, prefs)
                        if (previous != value && FcmPush.enabled(prefs)) FcmPush.disconnect(this)
                        if (BackendSecurityPolicy.replaceAdminToken(this, prefs, value)) {
                            if (previous != value) RelayLeaseManager.clear()
                            if (value.isEmpty()) NotificationBar.stop(this, prefs)
                            else NotificationBar.reconcile(this, prefs)
                            result.success(null)
                        }
                        else result.error("credential_write_failed", "Could not securely save credential", null)
                    }
                    "getOwnerUserId" -> {
                        result.success(BackendSecurityPolicy.ownerUserId(prefs).ifBlank { null })
                    }
                    "setOwnerUserId" -> {
                        val value = call.argument<String>("value").orEmpty().trim()
                        val previous = BackendSecurityPolicy.ownerUserId(prefs)
                        if (previous.isNotBlank() && previous != value && FcmPush.enabled(prefs)) {
                            FcmPush.disconnect(this)
                        }
                        if (value.isBlank()) {
                            prefs.edit().remove(BackendSecurityPolicy.OWNER_USER_ID_KEY).apply()
                        } else {
                            prefs.edit().putString(BackendSecurityPolicy.OWNER_USER_ID_KEY, value).apply()
                        }
                        if (previous != value) {
                            RelayLeaseManager.clear()
                            NotificationBar.reconcile(this, prefs)
                            MobileDeliveryStateStore.of(prefs).clearCursorForScopeChange()
                        }
                        result.success(null)
                    }
                    "getSessionCharacterId" -> {
                        result.success(
                            sessionCharacterId(
                                prefs,
                                call.argument<String>("origin"),
                                call.argument<String>("owner"),
                            ),
                        )
                    }
                    "setSessionCharacterId" -> {
                        val priorCharacter = sessionCharacterId(
                            prefs, call.argument<String>("origin"), call.argument<String>("owner"),
                        )
                        val nextCharacter = call.argument<String>("characterId")
                        if (priorCharacter != nextCharacter) RelayLeaseManager.clear()
                        val rebind = FcmPush.enabled(prefs) && priorCharacter != nextCharacter
                        if (rebind) FcmPush.disconnect(this)
                        setSessionCharacterId(
                            prefs,
                            call.argument<String>("origin"),
                            call.argument<String>("owner"),
                            nextCharacter,
                        )
                        NotificationBar.reconcile(this, prefs)
                        if (rebind && !nextCharacter.isNullOrBlank()) {
                            FcmPush.setEnabled(this, true, nextCharacter)
                        }
                        result.success(null)
                    }
                    "getTrustedCleartextOrigins" -> {
                        result.success(BackendSecurityPolicy.trustedCleartextOrigins(prefs).toList())
                    }
                    "addTrustedCleartextOrigin" -> {
                        val value = call.argument<String>("value").orEmpty()
                        result.success(BackendSecurityPolicy.addTrustedCleartextOrigin(prefs, value))
                    }
                    "getScreenContextUploadEnabled" -> {
                        result.success(BackendSecurityPolicy.screenContextUploadEnabled(prefs))
                    }
                    "setScreenContextUploadEnabled" -> {
                        val value = call.argument<Boolean>("value") ?: false
                        prefs.edit()
                            .putBoolean(BackendSecurityPolicy.SCREEN_CONTEXT_UPLOAD_ENABLED_KEY, value)
                            .apply()
                        result.success(null)
                    }
                    "getCustomThemePalette" -> {
                        // Opaque theme JSON includes local dreamAppearance v1 presets;
                        // getCustomThemePalette is also their read-only observation path.
                        result.success(prefs.getString("customThemePalette", null))
                    }
                    "setCustomThemePalette" -> {
                        val value = call.argument<String>("value").orEmpty()
                        if (prefs.edit().putString("customThemePalette", value).commit()) {
                            result.success(null)
                        } else {
                            result.error("theme_save_failed", "Theme preferences could not be saved", null)
                        }
                    }
                    "deleteCustomThemePalette" -> {
                        prefs.edit().remove("customThemePalette").apply()
                        result.success(null)
                    }
                    "getProfileDisplayName" -> {
                        result.success(loadProfileDisplayName(prefs, characterSlot(call)))
                    }
                    "setProfileDisplayName" -> {
                        val value = call.argument<String>("value").orEmpty().trim()
                        saveProfileDisplayName(prefs, characterSlot(call), value)
                        MobileNotificationService.instance?.refreshIdentity()
                        result.success(null)
                    }
                    "cacheCharacterDisplayName" -> {
                        // Fully-resolved display name for the *current* Reality session.
                        // Background notifications prefer envelope char_id + per-character
                        // profileDisplayName.{id}; this cache is the unscoped/legacy fallback.
                        // Clicking a notification still only sets pendingOpenLatestMessage and
                        // does not switch this-device session character.
                        val value = call.argument<String>("value").orEmpty().trim()
                        val origin = BackendSecurityPolicy.originFor(prefs.getString("backendBaseUrl", "").orEmpty()).orEmpty()
                        val owner = BackendSecurityPolicy.ownerUserId(prefs)
                        val selected = prefs.getString("sessionCharacterId.$origin|$owner", null)?.trim().orEmpty()
                        val scoped = "cachedCharacterDisplayName.$origin|$owner|$selected"
                        if (value.isBlank()) {
                            prefs.edit().remove("cachedCharacterDisplayName").remove(scoped).apply()
                        } else {
                            prefs.edit().putString("cachedCharacterDisplayName", value).putString(scoped, value).apply()
                        }
                        MobileNotificationService.instance?.refreshIdentity()
                        result.success(null)
                    }
                    "pickProfileImage" -> {
                        pickProfileImage(result)
                    }
                    "pickChatBackgroundImage" -> {
                        pickProfileImage(result)
                    }
                    "pickUploadFile" -> {
                        pickUploadFile(result)
                    }
                    "pickPdfFile" -> {
                        pickPdfFile(result)
                    }
                    "pickUploadImages" -> {
                        pickUploadImages(result)
                    }
                    "loadProfileAvatar" -> {
                        result.success(loadProfileAvatar(prefs, characterSlot(call)))
                    }
                    "saveProfileAvatar" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null) {
                            result.success(false)
                        } else {
                            result.success(saveProfileAvatar(bytes, characterSlot(call)))
                            MobileNotificationService.instance?.refreshIdentity()
                        }
                    }
                    "deleteProfileAvatar" -> {
                        deleteProfileAvatar(characterSlot(call))
                        MobileNotificationService.instance?.refreshIdentity()
                        result.success(null)
                    }
                    "getChatAppearance" -> {
                        val background = chatBackgroundFile()
                        val nightBackground = File(filesDir, "chat_background_night.image")
                        if (!prefs.getBoolean("splitChatBackgroundMigrated", false)) {
                            if (background.exists() && !nightBackground.exists()) background.copyTo(nightBackground)
                            prefs.edit().putBoolean("splitChatBackgroundMigrated", true).apply()
                        }
                        result.success(
                            mapOf(
                                "bytes" to if (background.exists()) background.readBytes() else null,
                                "nightBytes" to if (nightBackground.exists()) nightBackground.readBytes() else null,
                                "blur" to prefs.getFloat("chatBackgroundBlur", 0f).toDouble(),
                                "opacity" to prefs.getFloat("chatBubbleOpacity", 0.94f).toDouble(),
                            ),
                        )
                    }

        else -> return false
    }
    return true
}
