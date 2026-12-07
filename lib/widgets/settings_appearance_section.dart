import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/personalization_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import '../models/ui_layout.dart';
import 'common_widgets.dart';
import 'conversation_calendar_widgets.dart';
import 'layout_settings.dart';
import 'personalization_widgets.dart';
import 'settings_editor_widgets.dart';
import 'settings_module.dart';

/// Appearance section of the settings page (theme presets, layouts,
/// chat backgrounds, display prefs). Extracted from SettingsPage, which
/// remains the composition root; all state stays owned by the caller.

class SettingsAppearanceSection extends StatelessWidget {
  const SettingsAppearanceSection({
    super.key,
    this.personalization,
    this.dailyLayout = DailyLayout.classic,
    this.dreamLayout = DreamLayout.classic,
    this.onDailyLayout,
    this.onDreamLayout,
    required this.c,
    this.lightThemePresetName,
    this.darkThemePresetName,
    required this.prefs,
    this.chatBackground,
    this.nightChatBackground,
    this.onImportNightChatBackground,
    this.onResetNightChatBackground,
    required this.onManageThemes,
    this.onManageThemesForMode,
    this.onManageDreamThemes,
    required this.onPrefs,
    this.onImportChatBackground,
    this.onResetChatBackground,
  });

  final PersonalizationController? personalization;
  final DailyLayout dailyLayout;
  final DreamLayout dreamLayout;
  final ValueChanged<DailyLayout>? onDailyLayout;
  final ValueChanged<DreamLayout>? onDreamLayout;
  final YxPalette c;
  final String? lightThemePresetName;
  final String? darkThemePresetName;
  final YxPrefs prefs;
  final Uint8List? chatBackground;
  final Uint8List? nightChatBackground;
  final VoidCallback? onImportNightChatBackground;
  final VoidCallback? onResetNightChatBackground;
  final VoidCallback onManageThemes;
  final ValueChanged<bool>? onManageThemesForMode;
  final VoidCallback? onManageDreamThemes;
  final ValueChanged<YxPrefs> onPrefs;
  final VoidCallback? onImportChatBackground;
  final VoidCallback? onResetChatBackground;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return
      SettingsModule(
                      c: c,
                      title: l10n.settingsAppearanceSection,
                      icon: Icons.palette_outlined,
                      children: [
                        if (onDailyLayout != null && onDreamLayout != null)
                          LayoutSettings(
                            c: c,
                            daily: dailyLayout,
                            dream: dreamLayout,
                            onDaily: onDailyLayout!,
                            onDream: onDreamLayout!,
                          ),
                        CalendarPaletteSetting(
                          c: c,
                          value: prefs.calendarPalette,
                          onChanged: (value) =>
                              onPrefs(prefs.copyWith(calendarPalette: value)),
                        ),
                        for (final night in [false, true])
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            title: Text(
                              night
                                  ? l10n.nightAppearanceTheme
                                  : l10n.dayAppearanceTheme,
                              style: serif(c, 16),
                            ),
                            subtitle: Text(
                              night
                                  ? (darkThemePresetName ?? l10n.themeNight)
                                  : (lightThemePresetName ?? l10n.themePaper),
                              style: mono(c, 12),
                            ),
                            trailing: Icon(Icons.chevron_right, color: c.ink3),
                            onTap: () =>
                                (onManageThemesForMode ?? (_) => onManageThemes())(
                                  night,
                                ),
                          ),
                        ListTile(
                          title: Text(l10n.dreamAppearanceTheme, style: serif(c, 16)),
                          subtitle: Text(
                            dreamLayoutLabel(l10n, dreamLayout),
                            style: mono(c, 12),
                          ),
                          trailing: Icon(Icons.chevron_right, color: c.ink3),
                          onTap: onManageDreamThemes,
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsDayChatBackgroundTitle,
                          subtitle: l10n.settingsChatBackgroundSubtitle,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (chatBackground != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.memory(
                                    chatBackground!,
                                    width: 64,
                                    height: 40,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              YxIconButton(
                                c: c,
                                icon: Icons.add_photo_alternate_outlined,
                                onPressed: onImportChatBackground ?? () {},
                                tooltip: l10n.settingsImportChatBackgroundTooltip,
                                size: 30,
                              ),
                              if (chatBackground != null)
                                YxIconButton(
                                  c: c,
                                  icon: Icons.restore_rounded,
                                  onPressed: onResetChatBackground ?? () {},
                                  tooltip: l10n.settingsResetChatBackgroundTooltip,
                                  size: 30,
                                ),
                            ],
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsNightChatBackgroundTitle,
                          subtitle: l10n.settingsChatBackgroundSubtitle,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (nightChatBackground != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.memory(
                                    nightChatBackground!,
                                    width: 64,
                                    height: 40,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              YxIconButton(
                                c: c,
                                icon: Icons.add_photo_alternate_outlined,
                                onPressed: onImportNightChatBackground ?? () {},
                                tooltip: l10n.settingsImportChatBackgroundTooltip,
                                size: 30,
                              ),
                              if (nightChatBackground != null)
                                YxIconButton(
                                  c: c,
                                  icon: Icons.restore_rounded,
                                  onPressed: onResetNightChatBackground ?? () {},
                                  tooltip: l10n.settingsResetChatBackgroundTooltip,
                                  size: 30,
                                ),
                            ],
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsFontSizeTitle,
                          subtitle: l10n.settingsFontSizeSubtitle(
                            prefs.fontSize.round(),
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: Slider(
                              value: prefs.fontSize,
                              min: 14,
                              max: 20,
                              divisions: 6,
                              activeColor: c.character,
                              onChanged: (value) =>
                                  onPrefs(prefs.copyWith(fontSize: value)),
                            ),
                          ),
                        ),
                        if (personalization != null)
                          FontSettings(c: c, controller: personalization!),
                        SettingsRow(
                          c: c,
                          title: l10n.showToolActivity,
                          subtitle: l10n.toolActivityLocal,
                          child: Switch(
                            value: prefs.showToolActivity,
                            onChanged: (value) =>
                                onPrefs(prefs.copyWith(showToolActivity: value)),
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.showReasoning,
                          subtitle: l10n.reasoningLocal,
                          child: Switch(
                            value: prefs.showReasoning,
                            onChanged: (value) =>
                                onPrefs(prefs.copyWith(showReasoning: value)),
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.expandReasoning,
                          subtitle: l10n.reasoningLocal,
                          child: Switch(
                            value: prefs.expandReasoning,
                            onChanged: (value) =>
                                onPrefs(prefs.copyWith(expandReasoning: value)),
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.reasoningOpacity,
                          subtitle: '${(prefs.reasoningOpacity * 100).round()}%',
                          child: SizedBox(
                            width: double.infinity,
                            child: Slider(
                              value: prefs.reasoningOpacity,
                              min: 0,
                              max: 1,
                              divisions: 20,
                              onChanged: (value) =>
                                  onPrefs(prefs.copyWith(reasoningOpacity: value)),
                            ),
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsShowChatTimeTitle,
                          subtitle: l10n.settingsShowChatTimeSubtitle,
                          child: Switch(
                            value: prefs.showChatTime,
                            onChanged: (value) =>
                                onPrefs(prefs.copyWith(showChatTime: value)),
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsShowAvatarTitle,
                          subtitle: l10n.settingsShowAvatarSubtitle,
                          child: Switch(
                            value: prefs.showYouAvatar,
                            onChanged: (value) =>
                                onPrefs(prefs.copyWith(showYouAvatar: value)),
                          ),
                        ),
                      ],
                    );
  }
}
