import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'common_widgets.dart';

/// Four-mode dream entrance preparation panel:
/// sandbox (Free), scenario (Story), rpg (RPG), and a reserved mirror slot.
class DreamModePreparation extends StatelessWidget {
  const DreamModePreparation({
    super.key,
    required this.c,
    required this.selectedMode,
    required this.capabilities,
    required this.scenarios,
    required this.selectedScriptId,
    required this.loadingScenarios,
    required this.scenariosError,
    required this.settings,
    required this.worlds,
    required this.settingsBusy,
    required this.settingsError,
    required this.onSelectMode,
    required this.onSelectScript,
    required this.onRetryScenarios,
    required this.onUpdatePref,
    required this.onRetrySettings,
  });

  final YxPalette c;
  final String selectedMode;
  final DreamCapabilities capabilities;
  final List<DreamScenarioOption> scenarios;
  final String? selectedScriptId;
  final bool loadingScenarios;
  final String? scenariosError;
  final DreamSettings? settings;
  final List<PromptAssetOption> worlds;
  final bool settingsBusy;
  final String? settingsError;
  final ValueChanged<String> onSelectMode;
  final ValueChanged<String?> onSelectScript;
  final VoidCallback onRetryScenarios;
  final void Function(String field, String value) onUpdatePref;
  final VoidCallback onRetrySettings;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final rpgAvailable = capabilities.supportsMode('rpg');
    final modes = <_ModeSpec>[
      _ModeSpec(
        id: 'sandbox',
        icon: Icons.nights_stay_outlined,
        title: l.dreamModeSandboxTitle,
        hint: l.dreamModeSandboxHint,
      ),
      _ModeSpec(
        id: 'scenario',
        icon: Icons.menu_book_outlined,
        title: l.dreamModeScenarioTitle,
        hint: l.dreamModeScenarioHint,
      ),
      _ModeSpec(
        id: 'rpg',
        icon: Icons.casino_outlined,
        title: l.dreamModeRpgTitle,
        hint: rpgAvailable ? l.dreamModeRpgHint : l.dreamRpgUnsupported,
        badge: rpgAvailable ? null : l.dreamModeUnavailable,
        muted: !rpgAvailable,
      ),
      _ModeSpec(
        id: 'mirror',
        icon: Icons.auto_awesome_outlined,
        title: l.dreamModeMirrorTitle,
        hint: l.dreamModeMirrorHint,
        badge: l.dreamModeComingSoon,
        muted: true,
      ),
    ];

    final activeSpec = modes.firstWhere(
      (item) => item.id == selectedMode,
      orElse: () => modes.first,
    );
    final needsScript =
        selectedMode == 'scenario' || (selectedMode == 'rpg' && rpgAvailable);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 10.0;
              final tileWidth = (constraints.maxWidth - spacing) / 2;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final spec in modes)
                    SizedBox(
                      width: tileWidth,
                      child: _ModeTile(
                        key: ValueKey('dream-mode-${spec.id}'),
                        c: c,
                        spec: spec,
                        selected: spec.id == selectedMode,
                        onTap: () => onSelectMode(spec.id),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.surfaceSoft.withValues(alpha: 0.72),
              border: Border.all(color: c.surfaceEdge.withValues(alpha: 0.7)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeSpec.hint,
                  style: serif(c, 13.5, color: c.ink2).copyWith(height: 1.55),
                ),
                if (needsScript) ...[
                  const SizedBox(height: 12),
                  _buildScriptPicker(context),
                ],
                if (selectedMode == 'sandbox' || selectedMode == 'scenario')
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _DreamPrefsAccordion(
                      c: c,
                      settings: settings,
                      worlds: worlds,
                      busy: settingsBusy,
                      error: settingsError,
                      onUpdatePref: onUpdatePref,
                      onRetry: onRetrySettings,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScriptPicker(BuildContext context) {
    final l = context.l10n;
    if (loadingScenarios && scenarios.isEmpty) {
      return Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 1.6,
              color: c.character,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l.dreamScenarioLoading,
              style: serif(c, 13, color: c.ink2),
            ),
          ),
        ],
      );
    }
    if (scenariosError != null && scenarios.isEmpty) {
      return Row(
        children: [
          Expanded(
            child: Text(
              l.dreamScenarioLoadFailed,
              style: serif(c, 13, color: c.ink2),
            ),
          ),
          TextButton(onPressed: onRetryScenarios, child: Text(l.retryAction)),
        ],
      );
    }
    if (scenarios.isEmpty) {
      return Text(l.dreamScenarioEmpty, style: serif(c, 13, color: c.ink2));
    }
    final validSelected = scenarios.any((s) => s.id == selectedScriptId)
        ? selectedScriptId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.dreamScenarioPickTitle, style: mono(c, 11, color: c.ink3)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          dropdownColor: c.surface,
          value: validSelected,
          isExpanded: true,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: c.surfaceEdge),
            ),
          ),
          hint: Text(
            selectedMode == 'rpg'
                ? l.dreamRpgNeedsScript
                : l.dreamScenarioNeedsScript,
            style: serif(c, 13, color: c.ink3),
            overflow: TextOverflow.ellipsis,
          ),
          items: [
            for (final item in scenarios)
              DropdownMenuItem(
                value: item.id,
                child: Text(
                  item.title,
                  style: serif(
                    c,
                    14,
                    color: c.surface.computeLuminance() < .2
                        ? Colors.white
                        : c.ink1,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onSelectScript,
        ),
      ],
    );
  }
}

class _ModeSpec {
  const _ModeSpec({
    required this.id,
    required this.icon,
    required this.title,
    required this.hint,
    this.badge,
    this.muted = false,
  });

  final String id;
  final IconData icon;
  final String title;
  final String hint;
  final String? badge;
  final bool muted;
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    super.key,
    required this.c,
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final YxPalette c;
  final _ModeSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? c.character.withValues(alpha: spec.muted ? 0.45 : 0.85)
        : c.surfaceEdge.withValues(alpha: 0.75);
    final bgColor = selected
        ? c.characterSoft.withValues(alpha: spec.muted ? 0.45 : 0.82)
        : c.surfaceSoft.withValues(alpha: spec.muted ? 0.36 : 0.62);
    final titleColor = spec.muted ? c.ink2 : c.ink1;
    final iconColor = selected ? (spec.muted ? c.ink2 : c.character) : c.ink3;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: selected ? 1.2 : 0.9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Icon(spec.icon, size: 17, color: iconColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      spec.title,
                      style: serif(
                        c,
                        15,
                        color: titleColor,
                        weight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (spec.badge != null) ...[
                const SizedBox(height: 5),
                Text(
                  spec.badge!,
                  style: mono(c, 10, color: c.ink3),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DreamPrefsAccordion extends StatelessWidget {
  const _DreamPrefsAccordion({
    required this.c,
    required this.settings,
    required this.worlds,
    required this.busy,
    required this.error,
    required this.onUpdatePref,
    required this.onRetry,
  });

  final YxPalette c;
  final DreamSettings? settings;
  final List<PromptAssetOption> worlds;
  final bool busy;
  final String? error;
  final void Function(String field, String value) onUpdatePref;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 6, bottom: 4),
        title: Text(
          l.dreamEntryPrefsTitle,
          style: serif(c, 13.5, color: c.ink1, weight: FontWeight.w500),
        ),
        subtitle: Text(
          l.dreamEntryPrefsSubtitle,
          style: mono(c, 10.5, color: c.ink3),
        ),
        children: [
          if (settings == null && !busy)
            Row(
              children: [
                Expanded(
                  child: Text(
                    error ?? l.settingsDreamUnavailable,
                    style: serif(c, 12.5, color: c.ink2),
                  ),
                ),
                IconButton(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  tooltip: l.retryAction,
                ),
              ],
            )
          else ...[
            if (worlds.isNotEmpty || settings != null)
              _prefRow(
                label: l.settingsDreamWorldTitle,
                value: settings?.worldLayer,
                options: {
                  for (final w in worlds) w.id: w.label,
                  if (settings != null &&
                      !worlds.any((w) => w.id == settings!.worldLayer))
                    settings!.worldLayer: settings!.worldLayer,
                },
                enabled: !busy && settings != null && worlds.isNotEmpty,
                onChanged: (v) => onUpdatePref('world_layer', v),
              ),
            _prefRow(
              label: l.settingsDreamMemory,
              value: settings?.memoryAccess,
              options: {
                'card_only': l.settingsDreamCardOnly,
                'relationship_summary': l.settingsDreamRelationship,
                'full_snapshot': l.settingsDreamSnapshot,
              },
              enabled: !busy && settings != null,
              onChanged: (v) => onUpdatePref('memory_access', v),
            ),
            _prefRow(
              label: l.settingsDreamBoundary,
              value: settings?.boundaryLevel,
              options: {
                'vague': l.settingsDreamVague,
                'body_perceptible': l.settingsDreamBody,
                'numbers_visible': l.settingsDreamNumbers,
                'threshold_break': l.settingsDreamThreshold,
              },
              enabled: !busy && settings != null,
              onChanged: (v) => onUpdatePref('boundary_level', v),
            ),
            _prefRow(
              label: l.settingsDreamLucidity,
              value: settings?.lucidMode,
              options: {
                'lucid_shared': l.settingsDreamLucid,
                'non_lucid': l.settingsDreamNonLucid,
              },
              enabled: !busy && settings != null,
              onChanged: (v) => onUpdatePref('lucid_mode', v),
            ),
            if (busy) const LinearProgressIndicator(minHeight: 2),
          ],
        ],
      ),
    );
  }

  Widget _prefRow({
    required String label,
    required String? value,
    required Map<String, String> options,
    required bool enabled,
    required ValueChanged<String> onChanged,
  }) {
    final items = {
      ...options,
      if (value != null && !options.containsKey(value)) value: value,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: serif(c, 13, color: c.ink2)),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                dropdownColor: c.surface,
                isExpanded: true,
                isDense: true,
                value: value,
                items: [
                  for (final entry in items.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        entry.value,
                        style: serif(
                          c,
                          13,
                          color: c.surface.computeLuminance() < .2
                              ? Colors.white
                              : c.ink1,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: !enabled
                    ? null
                    : (v) {
                        if (v != null) onChanged(v);
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
