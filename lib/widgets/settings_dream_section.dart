import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'settings_editor_widgets.dart';
import 'settings_module.dart';

/// Dream section of the settings page (memory access, boundary,
/// lucidity, world layer, lorebook, jailbreak presets). Extracted from
/// SettingsPage, which remains the composition root; all state stays
/// owned by the caller.

class SettingsDreamSection extends StatelessWidget {
  const SettingsDreamSection({
    super.key,
    required this.c,
    required this.dreamSettings,
    required this.settingsBusy,
    required this.settingsError,
    required this.onDreamLorebook,
    required this.onDreamWorldLayer,
    required this.onDreamJailbreak,
    this.dreamWorlds = const [],
    this.dreamPresets = const [],
    this.onRetryDream,
    this.onDreamContext,
    this.dreamActive = false,
  });

  final YxPalette c;
  final DreamSettings? dreamSettings;
  final bool settingsBusy;
  final String? settingsError;
  final ValueChanged<bool> onDreamLorebook;
  final ValueChanged<String> onDreamWorldLayer;
  final ValueChanged<String> onDreamJailbreak;
  final List<PromptAssetOption> dreamWorlds;
  final List<PromptAssetOption> dreamPresets;
  final VoidCallback? onRetryDream;
  final void Function(String field, String value)? onDreamContext;
  final bool dreamActive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return
      SettingsModule(
                      c: c,
                      title: l10n.settingsDreamModule,
                      icon: Icons.cloud_outlined,
                      children: [
                        for (final entry
                            in <String, (String, String?, Map<String, String>)>{
                              'memory_access': (
                                l10n.settingsDreamMemory,
                                dreamSettings?.memoryAccess,
                                {
                                  'card_only': l10n.settingsDreamCardOnly,
                                  'relationship_summary':
                                      l10n.settingsDreamRelationship,
                                  'full_snapshot': l10n.settingsDreamSnapshot,
                                },
                              ),
                              'boundary_level': (
                                l10n.settingsDreamBoundary,
                                dreamSettings?.boundaryLevel,
                                {
                                  'vague': l10n.settingsDreamVague,
                                  'body_perceptible': l10n.settingsDreamBody,
                                  'numbers_visible': l10n.settingsDreamNumbers,
                                  'threshold_break': l10n.settingsDreamThreshold,
                                },
                              ),
                              'lucid_mode': (
                                l10n.settingsDreamLucidity,
                                dreamSettings?.lucidMode,
                                {
                                  'lucid_shared': l10n.settingsDreamLucid,
                                  'non_lucid': l10n.settingsDreamNonLucid,
                                },
                              ),
                            }.entries)
                          SettingsRow(
                            c: c,
                            title: entry.value.$1,
                            subtitle: l10n.settingsDreamNextEntry,
                            child: SizedBox(
                              width: 220,
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: entry.value.$2,
                                items: [
                                  for (final option in {
                                    ...entry.value.$3,
                                    if (entry.value.$2 != null &&
                                        !entry.value.$3.containsKey(entry.value.$2))
                                      entry.value.$2!: entry.value.$2!,
                                  }.entries)
                                    DropdownMenuItem(
                                      value: option.key,
                                      child: Text(option.value),
                                    ),
                                ],
                                onChanged:
                                    settingsBusy ||
                                        dreamActive ||
                                        dreamSettings == null
                                    ? null
                                    : (v) {
                                        if (v != null) {
                                          onDreamContext?.call(entry.key, v);
                                        }
                                      },
                              ),
                            ),
                          ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsDreamLorebookTitle,
                          subtitle: l10n.settingsDreamLorebookSubtitle,
                          child: Switch(
                            value: dreamSettings?.enableDreamLorebook ?? true,
                            onChanged:
                                settingsBusy || dreamActive || dreamSettings == null
                                ? null
                                : onDreamLorebook,
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsDreamWorldTitle,
                          subtitle: l10n.settingsDreamNextEntry,
                          child: SizedBox(
                            width: 220,
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: dreamSettings?.worldLayer,
                              items: [
                                for (final option in {
                                  for (final o in dreamWorlds) o.id: o.label,
                                  if (dreamSettings != null &&
                                      !dreamWorlds.any(
                                        (o) => o.id == dreamSettings!.worldLayer,
                                      ))
                                    dreamSettings!.worldLayer:
                                        dreamSettings!.worldLayer,
                                }.entries)
                                  DropdownMenuItem(
                                    value: option.key,
                                    child: Text(
                                      option.value,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged:
                                  settingsBusy ||
                                      dreamActive ||
                                      dreamSettings == null ||
                                      dreamWorlds.isEmpty
                                  ? null
                                  : (v) {
                                      if (v != null) onDreamWorldLayer(v);
                                    },
                            ),
                          ),
                        ),
                        SettingsRow(
                          c: c,
                          title: l10n.settingsDreamJailbreakTitle,
                          subtitle: l10n.settingsDreamNextEntry,
                          child: PromptOptionChips(
                            c: c,
                            options: [
                              for (final option in {
                                for (final o in dreamPresets) o.id: o.label,
                                for (final id
                                    in dreamSettings?.jailbreakPresets ?? <String>[])
                                  if (!dreamPresets.any((o) => o.id == id)) id: id,
                              }.entries)
                                PromptAssetOption(
                                  id: option.key,
                                  label: option.value,
                                ),
                            ],
                            selected: dreamSettings?.jailbreakPresets.toSet() ?? {},
                            disabled:
                                settingsBusy ||
                                dreamActive ||
                                dreamSettings == null ||
                                dreamPresets.isEmpty,
                            onToggle: onDreamJailbreak,
                          ),
                        ),
                        if (settingsBusy) const LinearProgressIndicator(),
                        if (settingsError != null ||
                            dreamSettings == null && !settingsBusy)
                          ListTile(
                            title: Text(
                              settingsError ?? l10n.settingsDreamUnavailable,
                            ),
                            trailing: IconButton(
                              onPressed: onRetryDream,
                              icon: const Icon(Icons.refresh_rounded),
                              tooltip: l10n.capabilityRefreshTooltip,
                            ),
                          ),
                      ],
                    );
  }
}
