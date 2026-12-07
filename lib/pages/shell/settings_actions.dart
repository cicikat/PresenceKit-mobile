import '../../models/ui_layout.dart';
import '../../widgets/layout_settings.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/attachment_coordinator.dart';
import '../../controllers/theme_controller.dart';
import '../../models/app_models.dart';
import '../../models/background_status.dart';
import '../../l10n/l10n.dart';
import '../../widgets/settings_editor_widgets.dart';
import '../../widgets/settings_widgets.dart';
import '../../widgets/notification_settings.dart';
import '../../widgets/upload_feedback_widgets.dart';

import 'shell_host.dart';

class ShellSettingsActions {
  ShellSettingsActions(this.host);
  final SettingsHost host;
  void openSettings() {
    var requestedBackendSettings = false;
    var notificationTestMode = false;
    Navigator.of(host.context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ListenableBuilder(
          listenable: Listenable.merge([
            host.dreamController,
            host.connectionController,
            host.themeController,
            host.personalization,
            host.localeController,
            host.profileStatusController,
            host.profileAppearance,
            host.capabilitySettings,
          ]),
          builder: (context, _) => StatefulBuilder(
            builder: (context, sheetSetState) {
              if (!requestedBackendSettings) {
                requestedBackendSettings = true;
                unawaited(
                  Future<void>(() async {
                    final results = await Future.wait<dynamic>([
                      host.dreamController.loadSettings(),
                      host.relayService.loadNotificationGateStatus(),
                      host.loadPromptAssets(),
                      host.profileStatusController.load(),
                    ]);
                    notificationTestMode =
                        (results[1] as NotificationGateStatus).testModeEnabled;
                    if (context.mounted) sheetSetState(() {});
                  }),
                );
              }

              void updatePrefs(YxPrefs prefs) {
                unawaited(host.profileAppearance.savePrefs(prefs));
              }

              void updateTheme(bool dark) {
                unawaited(
                  host.themeController.setMode(
                    dark ? AppThemeMode.dark : AppThemeMode.light,
                  ),
                );
              }

              void manageThemes(bool selectingDark) {
                unawaited(
                  host.openThemePresetManager(selectingDark: selectingDark),
                );
              }

              return SettingsPage(
                notificationControls: NotificationSettings(
                  c: host.c,
                  hasCredential: host.hasAdminToken,
                  characterId: host.currentCharacterId,
                  onEditRelay: host.openRelaySettings,
                  onChanged: host.capabilitySettings.restore,
                ),
                profileContent: host.buildProfile(
                  onChanged: () {
                    if (context.mounted) sheetSetState(() {});
                  },
                ),
                personalization: host.personalization,
                c: host.c,
                language: host.localeController.language,
                dark: host.themeController.isDark,
                lightThemePresetName:
                    host.themeController.lightThemePreset?.name ??
                    (host.themeController.dailyLayout == DailyLayout.classic
                        ? null
                        : dailyLayoutLabel(
                            context.l10n,
                            host.themeController.dailyLayout,
                          )),
                darkThemePresetName:
                    host.themeController.darkThemePreset?.name ??
                    (host.themeController.dailyLayout == DailyLayout.classic
                        ? null
                        : dailyLayoutLabel(
                            context.l10n,
                            host.themeController.dailyLayout,
                          )),
                dailyLayout: host.themeController.dailyLayout,
                dreamLayout: host.themeController.dreamLayout,
                onDailyLayout: (v) =>
                    unawaited(host.themeController.setDailyLayout(v)),
                onDreamLayout: (v) =>
                    unawaited(host.themeController.setDreamLayout(v)),
                themePresetCount: host.themeController.presets.length,
                prefs: host.prefs,
                profileDisplayName: host.profileDisplayName,
                profileAvatarBytes: host.profileAppearance.profileAvatarBytes,
                chatBackground: host.prefs.chatBackground,
                nightChatBackground: host.prefs.nightChatBackground,
                onImportNightChatBackground: () async {
                  await host.importChatBackground(night: true);
                  if (context.mounted) sheetSetState(() {});
                },
                onResetNightChatBackground: () async {
                  await host.resetChatBackground(night: true);
                  if (context.mounted) sheetSetState(() {});
                },

                dreamSettings: host.dreamController.settings,
                onDreamContext: (field, value) async {
                  await host.dreamController.updateSettings(
                    memoryAccess: field == 'memory_access' ? value : null,
                    boundaryLevel: field == 'boundary_level' ? value : null,
                    lucidMode: field == 'lucid_mode' ? value : null,
                  );
                  if (context.mounted) sheetSetState(() {});
                },
                dreamWorlds: host.dreamController.worlds,
                dreamPresets: host.dreamController.presets,
                onOpenSystemControls: () =>
                    host.openCapabilityCheck(controlsOnly: true),
                onRetryDream: () async {
                  await host.dreamController.loadSettings();
                  if (context.mounted) sheetSetState(() {});
                },
                dreamActive: host.dreamController.state?.isActive == true,
                settingsBusy:
                    host.dreamController.loadingSettings ||
                    host.dreamController.savingSettings,
                settingsError: host.dreamController.settingsError,

                onTheme: updateTheme,
                onLanguage: (language) {
                  unawaited(host.localeController.setLanguage(language));
                  sheetSetState(() {});
                },
                onManageThemes: () => manageThemes(host.themeController.isDark),
                onManageThemesForMode: manageThemes,
                onManageDreamThemes: () =>
                    unawaited(host.openDreamAppearance()),
                onPrefs: updatePrefs,
                onEditProfileName: () async {
                  await host.editProfileName();
                  if (context.mounted) sheetSetState(() {});
                },
                onImportProfileAvatar: () async {
                  await host.importProfileAvatar();
                  if (context.mounted) sheetSetState(() {});
                },
                onResetProfileAvatar: () {
                  host.resetProfileAvatar();
                  sheetSetState(() {});
                },
                onImportChatBackground: () async {
                  await host.importChatBackground();
                  if (context.mounted) sheetSetState(() {});
                },
                onResetChatBackground: () async {
                  await host.resetChatBackground();
                  if (context.mounted) sheetSetState(() {});
                },
                onImportDreamBackground: () async {
                  await host.importDreamBackground();
                  if (context.mounted) sheetSetState(() {});
                },
                onResetDreamBackground: host.resetDreamBackground,
                hasAdminToken: host.hasAdminToken,
                backgroundNotifications:
                    host.capabilitySettings.backgroundNotifications,
                backendBaseUrl: host.backendBaseUrl,
                ownerUserId: host.ownerUserId,
                notificationTestMode: notificationTestMode,
                onEditCredential: () async {
                  await host.openAdminTokenSettings();
                  await host.dreamController.loadSettings();
                },
                onEditBackend: () async {
                  await host.openBackendSettings();
                  await host.dreamController.loadSettings();
                },
                onEditRelay: host.openRelaySettings,
                onBackgroundNotifications: (enabled) {
                  unawaited(host.changeBackgroundNotifications(enabled));
                },
                onNotificationTestMode: (enabled) {
                  sheetSetState(() => notificationTestMode = enabled);
                  unawaited(
                    host.capabilitySettings.setNotificationTestMode(enabled),
                  );
                },
                onOpenCapabilities: host.openCapabilityCheck,
                onOpenVault: host.openVaultPage,
                stickerEnabled: host.capabilitySettings.stickerEnabled,
                autoPlayVoice: host.capabilitySettings.autoPlayVoice,
                onStickerEnabledChanged: (enabled) {
                  unawaited(host.capabilitySettings.setStickerEnabled(enabled));
                },
                onAutoPlayVoiceChanged: (enabled) {
                  unawaited(host.capabilitySettings.setAutoPlayVoice(enabled));
                },
                onDreamLorebook: (value) {
                  unawaited(() async {
                    await host.dreamController.updateSettings(
                      enableDreamLorebook: value,
                    );
                    if (context.mounted) sheetSetState(() {});
                  }());
                },
                onDreamWorldLayer: (value) {
                  unawaited(() async {
                    await host.dreamController.updateSettings(
                      worldLayer: value,
                    );
                    if (context.mounted) sheetSetState(() {});
                  }());
                },
                onDreamJailbreak: (value) {
                  unawaited(() async {
                    final selected = host
                        .dreamController
                        .settings!
                        .jailbreakPresets
                        .toSet();
                    if (!selected.remove(value)) selected.add(value);
                    await host.dreamController.updateSettings(
                      jailbreakPresets: selected.toList(),
                    );
                    if (context.mounted) sheetSetState(() {});
                  }());
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void openAttach() {
    if (!host.hasAdminToken) {
      unawaited(host.openAdminTokenSettings(required: true));
      return;
    }
    showModalBottomSheet<void>(
      context: host.context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AttachSheet(
        c: host.c,
        onUploadFile: () {
          Navigator.pop(context);
          unawaited(pickAndUploadFile());
        },
        onUploadImages: () {
          Navigator.pop(context);
          unawaited(pickAndUploadImages());
        },
      ),
    );
  }

  Future<void> pickAndUploadFile() async {
    if (!host.mounted) return;
    final context = host.context;
    final picked = await host.attachments.pickFile();
    if (!context.mounted || picked == null) return;
    switch (host.attachments.validateFile(picked)) {
      case AttachmentValidationError.typeUnsupported:
        UploadFeedback.fileTypeUnsupported(context);
        return;
      case AttachmentValidationError.tooLarge:
        UploadFeedback.fileTooLarge(context);
        return;
      case null:
        break;
    }
    await host.chatController.uploadFiles([
      picked,
    ], preview: host.attachments.filePreview(picked));
  }

  Future<void> pickAndUploadImages() async {
    if (!host.mounted) return;
    final context = host.context;
    final picked = await host.attachments.pickImages();
    if (!context.mounted || picked.isEmpty) return;
    switch (host.attachments.validateImages(picked)) {
      case AttachmentValidationError.typeUnsupported:
        UploadFeedback.imageTypeUnsupported(context);
        return;
      case AttachmentValidationError.tooLarge:
        UploadFeedback.imageTooLarge(context);
        return;
      case null:
        break;
    }
    final preview = UploadFeedback.imagePreview(
      context,
      count: picked.length,
      names: host.attachments.imageNamesPreview(picked),
      hasMore: host.attachments.imagesHaveMore(picked),
    );
    final message = await showDialog<String>(
      context: context,
      builder: (context) => const ImageCaptionDialog(),
    );
    if (!context.mounted || message == null) return;
    await host.chatController.uploadFiles(
      picked,
      preview: preview,
      message: message,
    );
  }
}
