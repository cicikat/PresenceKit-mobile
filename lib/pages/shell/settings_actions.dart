import '../../models/ui_layout.dart';
import '../../widgets/layout_settings.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/attachment_coordinator.dart';
import '../../controllers/theme_controller.dart';
import '../../models/app_models.dart';
import '../../l10n/l10n.dart';
import '../../widgets/settings_editor_widgets.dart';
import '../../widgets/settings_widgets.dart';
import '../../widgets/model_routing_settings.dart';
import '../../widgets/notification_settings.dart';
import '../../widgets/upload_feedback_widgets.dart';

import 'shell_host.dart';

class ShellSettingsActions {
  ShellSettingsActions(this.host);
  final SettingsHost host;
  void openSettings() {
    var requestedBackendSettings = false;
    Navigator.of(host.context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ListenableBuilder(
          listenable: Listenable.merge([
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
                    await Future.wait<dynamic>([
                      host.loadPromptAssets(),
                      host.profileStatusController.load(),
                    ]);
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
                modelRouting: host.hasAdminToken
                    ? ModelRoutingSettings(
                        c: host.c,
                        connection: host.connectionController,
                      )
                    : null,
                notificationControls: NotificationSettings(
                  key: ValueKey((
                    host.hasAdminToken,
                    host.backendBaseUrl,
                    host.ownerUserId,
                    host.currentCharacterId,
                  )),
                  c: host.c,
                  onSignIn: () async {
                    await host.openAdminTokenSettings();
                  },
                  onChanged: () async {
                    unawaited(host.profileAppearance.syncNotificationSubscriber());
                    await host.capabilitySettings.restore();
                  },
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

                onOpenSystemControls: () =>
                    host.openCapabilityCheck(controlsOnly: true),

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
                backendBaseUrl: host.backendBaseUrl,
                ownerUserId: host.ownerUserId,
                onEditCredential: () async {
                  await host.openAdminTokenSettings();
                },
                onEditBackend: () async {
                  await host.openBackendSettings();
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
