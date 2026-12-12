import '../../widgets/dream_appearance_manager.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/voice_input_controller.dart';
import '../../models/app_models.dart';
import '../../models/screen_context.dart';
import '../../l10n/l10n.dart';
import '../../services/backend_client.dart';
import '../../services/character_naming.dart';
import '../../widgets/capability_widgets.dart';
import '../../widgets/profile_widgets.dart';
import '../../widgets/settings_editor_widgets.dart';
import '../../widgets/theme_widgets.dart';

import 'shell_host.dart';

class ShellDeviceActions {
  ShellDeviceActions(this.host);
  final DeviceHost host;
  Future<void> openThemePresetManager({bool? selectingDark}) async {
    if (!host.mounted) return;
    final context = host.context;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ThemePresetManagerSheet(
        c: host.c,
        controller: host.themeController,
        selectingDark: selectingDark,
      ),
    );
  }

  Future<void> openDreamAppearance() => showModalBottomSheet<void>(
    context: host.context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => AnimatedBuilder(
      animation: host.profileAppearance,
      builder: (context, _) => DreamAppearanceManager(
        c: host.c,
        controller: host.themeController,
        prefs: host.prefs,
        onPrefs: (value) => unawaited(host.profileAppearance.savePrefs(value)),
        onImportBackground: importDreamBackground,
        onResetBackground: resetDreamBackground,
      ),
    ),
  );

  Future<void> lockScreenNow() async {
    if (!host.mounted) return;
    final context = host.context;
    final locked = await host.deviceController.lockScreen();
    if (!context.mounted) return;
    if (!locked) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.deviceAdminRequired)));
    }
  }

  Future<void> requestOrderAssistantPermission() async {
    if (!host.mounted) return;
    final context = host.context;
    final enabled = await host.deviceController.isAccessibilityEnabled();
    if (!context.mounted) return;
    if (enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.accessibilityAuthorized)),
      );
      return;
    }
    await host.deviceController.requestAccessibilityPermission();
  }

  Future<void> openShoppingApp(String target, String label) async {
    if (!host.mounted) return;
    final context = host.context;
    final opened = await host.deviceController.openShoppingApp(target);
    if (!context.mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.shoppingAppMissing(label))),
      );
    }
  }

  Future<void> showOrderBubble(String target, String label) async {
    if (!host.mounted) return;
    final context = host.context;
    final shown = await host.deviceController.showOrderBubble(target);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          shown
              ? context.l10n.orderBubbleShown(label)
              : context.l10n.overlayPermissionRequired,
        ),
      ),
    );
  }

  Future<String?> startVoiceRecording() async {
    final error = await host.voiceInputController.start();
    return error == null ? null : localizeVoiceError(error);
  }

  Future<VoiceInputResult> stopVoiceRecordingAndTranscribe() async {
    final result = await host.voiceInputController.stopAndTranscribe();
    return VoiceInputResult(
      text: result.text,
      error: result.error == null ? null : localizeVoiceError(result.error!),
    );
  }

  String localizeVoiceError(String error) {
    final l10n = host.context.l10n;
    if (error == 'session_scope_stale' || error == 'session_not_found') {
      return l10n.voiceSessionChanged;
    }
    if (error.contains('正在录音')) return l10n.voiceRecordingActive;
    if (error.contains('权限')) return l10n.voicePermissionDenied;
    if (error.contains('开始录音')) return l10n.voiceStartFailed;
    if (error.contains('没有正在')) return l10n.voiceNotActive;
    if (error == '录音失败') return l10n.voiceRecordingFailed;
    if (error.contains('访问凭证')) return l10n.voiceCredentialRequired;
    if (error.contains('转写')) return l10n.voiceTranscriptionFailed;
    return error;
  }

  Future<void> pushScreenContextOnce({bool silent = false}) async {
    if (!host.mounted) return;
    final context = host.context;
    await host.deviceController.pushScreenContext(silent: silent);
    if (!silent && context.mounted && host.deviceController.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.screenPushFailed(
              host.deviceController.lastError ?? '',
            ),
          ),
        ),
      );
    }
  }

  Future<ScreenContextSnapshot?> captureScreenContextForDebug({
    bool silent = false,
  }) async {
    if (!host.mounted) return null;
    final context = host.context;
    if (!await host.deviceController.isAccessibilityEnabled()) {
      if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.accessibilityRequiredForScreen)),
        );
      }
      return null;
    }
    final snapshot = await host.deviceController.captureForDebug();
    if ((snapshot == null || snapshot.isEmpty) && !silent && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.screenContextEmpty)));
    }
    return snapshot;
  }

  Future<void> pushScreenContextSnapshot(
    ScreenContextSnapshot snapshot, {
    bool silent = false,
  }) async {
    if (!host.mounted) return;
    final context = host.context;
    await host.deviceController.pushSnapshot(snapshot, silent: silent);
    if (!silent && context.mounted && host.deviceController.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.screenPushFailed(
              host.deviceController.lastError ?? '',
            ),
          ),
        ),
      );
    }
  }

  Future<void> pushBehaviorTest(String kind) async {
    if (!host.mounted) return;
    final context = host.context;
    final spec = BehaviorTestSpec.forKind(kind, context.l10n);
    try {
      await host.backend.pushMobileBehaviorTest(
        token: host.requireAdminToken(),
        userId: host.ownerUserId,
        content: spec.content,
        kind: spec.kind,
        delivery: spec.delivery,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.behaviorTestQueued(spec.label))),
      );
      await host.chatController.pollIfBackgroundUnavailable();
    } on BackendException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.behaviorTestFailed(e.message))),
      );
    }
  }

  Future<void> editProfileName() async {
    if (!host.mounted) return;
    final context = host.context;
    final value = await showDialog<String>(
      context: context,
      builder: (_) => ProfileNameDialog(
        c: host.c,
        initialName:
            cleanCharacterDisplayName(
              host.profileAppearance.profileNameOverride,
            ) ??
            '',
      ),
    );
    if (value == null) return;
    await host.profileAppearance.saveProfileName(
      cleanCharacterDisplayName(value),
    );
  }

  Future<void> importProfileAvatar() async {
    if (!host.mounted) return;
    final context = host.context;
    final sourceBytes = await host.profileAppearance.pickProfileImage();
    if (!context.mounted || sourceBytes == null) return;
    final cropped = await showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AvatarCropDialog(c: host.c, bytes: sourceBytes),
    );
    if (!context.mounted || cropped == null) return;
    final saved = await host.profileAppearance.saveAvatar(cropped);
    if (!context.mounted) return;
    if (!saved) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.avatarSaveFailed)));
    }
  }

  Future<void> resetProfileAvatar() => host.profileAppearance.deleteAvatar();

  Future<void> importChatBackground({bool night = false}) async {
    if (!host.mounted) return;
    final context = host.context;
    final sourceBytes = await host.profileAppearance.pickBackgroundImage();
    if (!context.mounted || sourceBytes == null) return;
    final draft = await showDialog<ChatBackgroundDraft>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ChatBackgroundEditorDialog(
        c: host.c,
        bytes: sourceBytes,
        initialBlur: host.prefs.chatBackgroundBlur,
        initialOpacity: host.prefs.chatBubbleOpacity,
      ),
    );
    if (!context.mounted || draft == null) return;
    final saved = await host.profileAppearance.saveChatBackground(
      night: night,
      bytes: draft.bytes,
      blur: draft.blur,
      opacity: draft.opacity,
    );
    if (!context.mounted) return;
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.chatBackgroundSaveFailed)),
      );
    }
  }

  Future<void> importDreamBackground() async {
    if (!host.mounted) return;
    final context = host.context;
    final bytes = await host.profileAppearance.pickBackgroundImage();
    if (!context.mounted || bytes == null) return;
    final draft = await showDialog<ChatBackgroundDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ChatBackgroundEditorDialog(
        c: host.c,
        bytes: bytes,
        initialBlur: 0,
        initialOpacity: 1,
      ),
    );
    if (!context.mounted || draft == null) return;
    await host.profileAppearance.saveDreamBackground(draft.bytes);
  }

  Future<void> resetDreamBackground() =>
      host.profileAppearance.resetDreamBackground();

  Future<void> resetChatBackground({bool night = false}) =>
      host.profileAppearance.resetChatBackground(night: night);

  Future<void> testBackendConnectivity() async {
    if (!host.mounted) return;
    final context = host.context;
    await host.chatController.activateMobile();
    if (!context.mounted) return;
    await Future.wait([
      host.chatController.loadHistory(),
      host.gardenController.load(),
    ]);
  }

  void openCapabilityCheck({bool controlsOnly = false}) {
    showModalBottomSheet<void>(
      context: host.context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CapabilitySheet(
        controlsOnly: controlsOnly,
        pushCharacter: () => host.currentCharacterId,
        c: host.c,
        onLoadStatus: host.capabilitySettings.loadStatus,
        onAmbientChanged: host.deviceController.handleAmbientChanged,
        phoneUsage: host.deviceController.phoneUsage,
        usageCharacter: () => host.profileAppearance.profileDisplayName,
        onLoadAmbientPolicy: host.deviceController.loadAmbientPolicy,
        onSaveAmbientPolicy:
            host.deviceController.saveAmbientPolicyForCharacter,
        onRequestNotifications:
            host.deviceService.requestNotificationPermission,
        onRequestIgnoreBatteryOptimizations:
            host.deviceService.requestIgnoreBatteryOptimizations,
        onRequestOverlay: host.deviceService.requestOverlayPermission,
        onRequestAccessibility:
            host.deviceService.requestAccessibilityPermission,
        onRequestDeviceAdmin: host.deviceService.requestDeviceAdmin,
        onRequestActivityRecognition:
            host.deviceController.requestActivityPermission,
        onToggleBackgroundNotifications: host.changeBackgroundNotifications,
        onToggleScreenContextUpload: host.changeScreenContextUploadEnabled,
        onTestBackend: testBackendConnectivity,
        onPushScreenContext: () => pushScreenContextOnce(silent: false),
        onCaptureScreenContext: captureScreenContextForDebug,
        onPushCapturedScreenContext: (snapshot) =>
            pushScreenContextSnapshot(snapshot, silent: false),
        onPushBehaviorTest: pushBehaviorTest,
        onDebugBackgroundDelivery: host.deviceService.debugBackgroundDelivery,
        onLoadBehaviorStatus: () => host.backend.loadBehaviorDecisionStatus(
          token: host.requireAdminToken(),
        ),
        onFetchDiagnostics: () =>
            host.backend.fetchDiagnostics(token: host.requireAdminToken()),
        onTestPhoneControl: (task) => host.backend.debugStartPhoneControl(
          task: task,
          token: host.requireAdminToken(),
        ),
        onEditBackend: host.openBackendSettings,
        historyLoaded: host.chatController.historyLoaded,
        loadingHistory: host.chatController.loadingHistory,
        historyError: host.chatController.historyError,
        gardenLoaded: host.gardenController.state != null,
        loadingGarden: host.gardenController.loading,
        gardenError: host.gardenController.error,
        mobileActive: host.chatController.mobileActive,
        pollingMobile: host.chatController.pollingMobile,
        mobileError: host.chatController.mobileError,
        mobileReceivedCount: host.chatController.mobileReceivedCount,
        lastMobileContent: host.chatController.lastMobileContent,
      ),
    );
  }
}
