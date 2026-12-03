import 'package:flutter/material.dart';
import '../../models/ui_layout.dart';
import '../layout_settings.dart';

import '../../controllers/theme_controller.dart';
import '../../models/app_models.dart';
import '../../models/theme_models.dart';
import '../../l10n/l10n.dart';
import '../common_widgets.dart';
import 'theme_color_editor.dart';

class ThemePresetManagerSheet extends StatelessWidget {
  const ThemePresetManagerSheet({
    super.key,
    required this.c,
    required this.controller,
    this.selectingDark,
  });

  final YxPalette c;
  final ThemeController controller;
  final bool? selectingDark;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.surfaceEdge)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              ThemeSheetHeader(c: c, title: l10n.themePresetsTitle),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.themePresetsDescription,
                        style: mono(c, 10.5, color: c.ink3),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        shape: const RoundedRectangleBorder(),
                      ),
                      onPressed: () => _create(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.newAction),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                ),
                onPressed: () async {
                  final ok = await controller.importFile(dark: selectingDark);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.l10n.themeImportFailed)),
                    );
                  }
                },
                icon: const Icon(Icons.file_open_outlined),
                label: Text(context.l10n.themeImportJson),
              ),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore),
                title: Text(
                  controller.dailyLayout == DailyLayout.classic
                      ? ((selectingDark ?? controller.isDark)
                            ? l10n.themeNight
                            : l10n.themePaper)
                      : dailyLayoutLabel(l10n, controller.dailyLayout),
                ),
                trailing:
                    (selectingDark == true
                            ? controller.darkThemePresetId
                            : controller.lightThemePresetId) ==
                        null
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => controller.select(null, dark: selectingDark),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                  itemCount: controller.presets.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: c.surfaceEdge.withValues(alpha: 0.4),
                  ),
                  itemBuilder: (context, index) =>
                      _presetCard(context, controller.presets[index]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetCard(BuildContext context, ThemeColorPreset preset) {
    final l10n = context.l10n;
    final selected =
        (selectingDark == null
            ? controller.activeId
            : selectingDark!
            ? controller.darkThemePresetId
            : controller.lightThemePresetId) ==
        preset.id;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      selected: selected,
      selectedTileColor: c.characterSoft.withValues(alpha: 0.4),
      leading: Icon(
        selected ? Icons.check_circle_outline : Icons.circle_outlined,
        size: 20,
        color: selected ? c.character : c.ink4,
      ),
      title: Text(preset.name, style: serif(c, 16, weight: FontWeight.w500)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            for (final color in [
              preset.palette.surface,
              preset.palette.character,
              preset.palette.ink1,
              preset.palette.userBubble,
            ])
              _ColorDot(color: color, border: c.surfaceEdge),
          ],
        ),
      ),
      onTap: () => controller.select(preset.id, dark: selectingDark),
      trailing: PopupMenuButton<String>(
        icon: Icon(Icons.more_horiz, color: c.ink3),
        shape: const RoundedRectangleBorder(),
        onSelected: (action) async {
          switch (action) {
            case 'edit':
              await _edit(context, preset);
            case 'reset':
              await controller.reset(preset.id);
            case 'export':
              await _export(context, preset);
            case 'delete':
              await _delete(context, preset);
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'edit',
            child: Text(preset.bundled ? l10n.themeCopyEdit : l10n.editAction),
          ),
          if (!preset.bundled)
            PopupMenuItem(value: 'reset', child: Text(l10n.themeResetColors)),
          const PopupMenuDivider(),
          PopupMenuItem(value: 'export', child: Text(l10n.themeExportMod)),
          if (!preset.bundled)
            PopupMenuItem(
              value: 'delete',
              child: Text(l10n.deleteAction, style: TextStyle(color: c.danger)),
            ),
        ],
      ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (context) => _NewPresetDialog(c: c),
    );
    if (result == null || !context.mounted) return;
    final preset = await controller.create(name: result.$1, base: result.$2);
    if (context.mounted) await _openEditor(context, preset);
  }

  Future<void> _edit(BuildContext context, ThemeColorPreset preset) async {
    final editable = preset.bundled
        ? await controller.duplicate(preset)
        : preset;
    if (context.mounted) await _openEditor(context, editable);
  }

  Future<void> _openEditor(
    BuildContext context,
    ThemeColorPreset preset,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ThemeColorEditorSheet(
        c: controller.activePalette ?? c,
        preset: preset,
        onSave: controller.savePreset,
      ),
    );
  }

  Future<void> _delete(BuildContext context, ThemeColorPreset preset) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(context.l10n.themeDeleteTitle),
        content: Text(context.l10n.themeDeleteWarning(preset.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.deleteAction),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.delete(preset.id);
  }

  Future<void> _export(BuildContext context, ThemeColorPreset preset) async {
    final ok = await controller.exportPreset(preset.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? context.l10n.themeExportSuccess : context.l10n.exportFailed,
        ),
      ),
    );
  }
}

class _NewPresetDialog extends StatefulWidget {
  const _NewPresetDialog({required this.c});
  final YxPalette c;

  @override
  State<_NewPresetDialog> createState() => _NewPresetDialogState();
}

class _NewPresetDialogState extends State<_NewPresetDialog> {
  late final TextEditingController _name;
  String _base = 'light';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!mounted || _nameInitialized) return;
    _name = TextEditingController(text: context.l10n.themeDefaultName);
    _nameInitialized = true;
  }

  bool _nameInitialized = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.c.surface,
      title: Text(context.l10n.themeNewTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(labelText: context.l10n.nameLabel),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'light',
                label: Text(context.l10n.themeLightBase),
              ),
              ButtonSegment(
                value: 'dark',
                label: Text(context.l10n.themeDarkBase),
              ),
            ],
            selected: {_base},
            onSelectionChanged: (value) => setState(() => _base = value.first),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancelAction),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_name.text, _base)),
          child: Text(context.l10n.createAction),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.border});
  final Color color;
  final Color border;
  final double size = 18;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.only(left: 3),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: border),
      ),
    );
  }
}
