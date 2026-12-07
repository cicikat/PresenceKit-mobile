import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/attachment_coordinator.dart';
import '../../controllers/capability_settings_controller.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/vault_controller.dart';
import '../../controllers/life_records_controller.dart';
import '../../controllers/connection_controller.dart';
import '../../controllers/device_controller.dart';
import '../../controllers/dream_controller.dart';
import '../../controllers/diary_controller.dart';
import '../../controllers/garden_controller.dart';
import '../../controllers/locale_controller.dart';
import '../../controllers/profile_appearance_controller.dart';
import '../../controllers/profile_status_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../controllers/personalization_controller.dart';
import '../../controllers/voice_input_controller.dart';
import '../../models/app_models.dart';
import '../../services/backend_client.dart';
import '../../services/device_services.dart';

/// Narrow host contracts for the app shell (fe-hygiene-r2 S4).
/// Each collaborator in this directory depends only on the interface
/// holding the members it actually uses; the shell State implements
/// all of them. Members no collaborator consumes are no longer part
/// of any contract and stay plain methods on the State.
abstract interface class ShellCoreHost {
  BuildContext get context;
  bool get mounted;
  void setState(VoidCallback fn);
  YxPalette get c;
}

abstract interface class ConnectionHost extends ShellCoreHost {
  ConnectionController get connectionController;
  String get backendBaseUrl;
  String? get backendError;
  set backendError(String? value);
  String get adminToken;
  BackendClient get backend;
  Future<void> invalidateIdentity({ required bool realmChanged, bool restartSync = false, });
  bool get hasAdminToken;
  CapabilitySettingsController get capabilitySettings;
  String get ownerUserId;
  RegExp get safeOwnerUserIdPattern;
  RegExp get safeRelayTopicPattern;
}

abstract interface class DeviceHost extends ShellCoreHost {
  BackendClient get backend;
  CapabilitySettingsController get capabilitySettings;
  String get ownerUserId;
  ThemeController get themeController;
  ProfileAppearanceController get profileAppearance;
  YxPrefs get prefs;
  DeviceController get deviceController;
  VoiceInputController get voiceInputController;
  String requireAdminToken();
  ChatController get chatController;
  GardenController get gardenController;
  String? get currentCharacterId;
  DeviceControlService get deviceService;
  Future<void> changeBackgroundNotifications(bool enabled);
  Future<void> changeScreenContextUploadEnabled(bool enabled);
  Future<void> openBackendSettings();
}

abstract interface class SessionHost extends ShellCoreHost {
  bool get hasAdminToken;
  ProfileAppearanceController get profileAppearance;
  ChatController get chatController;
  GardenController get gardenController;
  DreamController get dreamController;
  ProfileStatusController get profileStatusController;
  AppRoute get route;
  set route(AppRoute value);
  DiaryController get diaryController;
  void invalidateSecondaryViews();
}

abstract interface class SettingsHost extends ShellCoreHost {
  String? get currentCharacterId;
  ConnectionController get connectionController;
  String get backendBaseUrl;
  bool get hasAdminToken;
  CapabilitySettingsController get capabilitySettings;
  String get ownerUserId;
  ThemeController get themeController;
  ProfileAppearanceController get profileAppearance;
  YxPrefs get prefs;
  Future<void> importDreamBackground();
  Future<void> resetDreamBackground();
  ChatController get chatController;
  void openVaultPage();
  Future<void> changeBackgroundNotifications(bool enabled);
  Future<void> openBackendSettings();
  DreamController get dreamController;
  PersonalizationController get personalization;
  LocaleController get localeController;
  ProfileStatusController get profileStatusController;
  RelayStatusService get relayService;
  Future<void> loadPromptAssets();
  Future<void> openThemePresetManager({bool? selectingDark});
  Widget buildProfile({VoidCallback? onChanged});
  String get profileDisplayName;
  Future<void> importChatBackground({bool night = false});
  Future<void> resetChatBackground({bool night = false});
  void openCapabilityCheck({bool controlsOnly = false});
  Future<void> openDreamAppearance();
  Future<void> editProfileName();
  Future<void> importProfileAvatar();
  Future<void> resetProfileAvatar();
  Future<void> openAdminTokenSettings({bool required = false});
  Future<void> openRelaySettings();
  AttachmentCoordinator get attachments;
}

abstract interface class VaultHost extends ShellCoreHost {
  VaultController get vaultController;
  bool get isForeground;
}

abstract interface class RouteHost extends ShellCoreHost {
  String get adminToken;
  String get ownerUserId;
  BackendClient get backend;
  ThemeController get themeController;
  ProfileAppearanceController get profileAppearance;
  YxPrefs get prefs;
  VoiceInputController get voiceInputController;
  String requireAdminToken();
  ChatController get chatController;
  GardenController get gardenController;
  String? get currentCharacterId;
  DreamController get dreamController;
  PersonalizationController get personalization;
  ProfileStatusController get profileStatusController;
  Future<void> loadPromptAssets();
  String get profileDisplayName;
  Future<void> selectSessionCharacter(String characterId);
  AppRoute get route;
  set route(AppRoute value);
  void pickRoute(AppRoute route);
  void openSettings();
  GlobalKey<ScaffoldState> get scaffoldKey;
  LifeRecordsController get lifeRecordsController;
  void openAttach();
  Future<void> lockScreenNow();
  Future<void> requestOrderAssistantPermission();
  Future<void> openShoppingApp(String target, String label);
  Future<void> showOrderBubble(String target, String label);
  Future<String?> startVoiceRecording();
  Future<VoiceInputResult> stopVoiceRecordingAndTranscribe();
  Future<void> wakeFromDream();
  DiaryController get diaryController;
}
