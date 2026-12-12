import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/app_models.dart';
import '../widgets/common_widgets.dart';

/// Shared settings controls (row, prompt option chips, attach sheet),
/// split out of settings_editor_widgets.dart.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.c,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final YxPalette c;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final label = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: serif(c, 16, weight: FontWeight.w500)),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: c.ink3, height: 1.4),
              ),
            ],
          ],
        );
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.surfaceEdge)),
          ),
          child:
              !(child is Switch ||
                  child is YxIconButton ||
                  child is IconButton ||
                  child is FilledButton)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label,
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: child,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: 12),
                    child,
                  ],
                ),
        );
      },
    );
  }
}

class PromptOptionChips extends StatelessWidget {
  const PromptOptionChips({
    super.key,
    required this.c,
    required this.options,
    required this.selected,
    required this.disabled,
    required this.onToggle,
  });

  final YxPalette c;
  final List<PromptAssetOption> options;
  final Set<String> selected;
  final bool disabled;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return Text(context.l10n.noOptions, style: mono(c, 10.5, color: c.ink3));
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      children: [
        for (final option in options)
          FilterChip(
            label: Text(option.label),
            selected: selected.contains(option.id),
            onSelected: disabled ? null : (_) => onToggle(option.id),
          ),
      ],
    );
  }
}

class AttachSheet extends StatelessWidget {
  const AttachSheet({
    super.key,
    required this.c,
    required this.onUploadFile,
    required this.onUploadImages,
  });

  final YxPalette c;
  final VoidCallback onUploadFile;
  final VoidCallback onUploadImages;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final options = [
      (
        Icons.insert_drive_file_outlined,
        l10n.attachmentDocument,
        l10n.attachmentDocumentSubtitle,
        onUploadFile,
      ),
      (
        Icons.image_outlined,
        l10n.attachmentImage,
        l10n.attachmentImageSubtitle,
        onUploadImages,
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.surfaceEdge)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 3,
              decoration: BoxDecoration(
                color: c.ink4.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.attachmentSheetTitle,
                  style: mono(c, 10, color: c.ink3),
                ),
              ),
            ),
            for (final option in options)
              ListTile(
                leading: Icon(option.$1, color: c.ink2),
                title: Text(
                  option.$2,
                  style: serif(c, 17, weight: FontWeight.w500),
                ),
                subtitle: Text(option.$3, style: mono(c, 10.5, color: c.ink3)),
                onTap: option.$4,
              ),
          ],
        ),
      ),
    );
  }
}
