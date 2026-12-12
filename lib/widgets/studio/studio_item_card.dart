import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../controllers/studio_controller.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../models/studio_models.dart';
import '../chat_image.dart';
import '../artifact_reader.dart';
import '../../models/artifact_preview.dart';
import '../../services/chat_artifact_saver.dart';
import '../common_widgets.dart';

/// Shared read-only item card for Studio spaces and the library tab.
class StudioItemCard extends StatelessWidget {
  const StudioItemCard({
    super.key,
    required this.c,
    required this.controller,
    required this.item,
    this.saver = const ChatArtifactSaver(),
  });

  final YxPalette c;
  final StudioController controller;
  final StudioItem item;
  final ChatArtifactSaver saver;

  String _typeLabel(AppLocalizations l10n) => switch (item.kind) {
    'note' => l10n.studioTypeNote,
    'widget' =>
      item.widgetKind == 'html_artifact' ? 'HTML' : l10n.studioTypeWidget,
    'artifact_ref' => (item.data['mime'] ?? l10n.studioTypeArtifact).toString(),
    'self_ref' => l10n.studioTypeSelf,
    'diary_ref' => l10n.studioTypeDiary,
    'file' => l10n.studioTypeFile,
    _ => item.kind,
  };

  IconData _icon() => switch (item.kind) {
    'note' => Icons.sticky_note_2_outlined,
    'widget' =>
      item.widgetKind == 'html_artifact'
          ? Icons.web_asset_outlined
          : Icons.checklist_outlined,
    'artifact_ref' => Icons.insert_drive_file_outlined,
    'self_ref' => Icons.folder_open_outlined,
    'diary_ref' => Icons.menu_book_outlined,
    'file' => Icons.description_outlined,
    _ => Icons.description_outlined,
  };

  Future<void>? openReferencedContent(BuildContext context) {
    if (item.kind == 'file' ||
        (item.kind == 'self_ref' && item.ref.isNotEmpty)) {
      return _openSelfItem(context);
    }
    if (item.kind == 'diary_ref' &&
        item.ref.isNotEmpty &&
        controller.loadDiaryEntry != null) {
      return _openDiary(context);
    }
    if (controller.resolveArtifact(item) != null) {
      return _openArtifact(context);
    }
    return null;
  }

  Future<void> _showScopedDialog(BuildContext context, WidgetBuilder builder) {
    final scope = controller.identityGeneration;
    return showDialog<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => scope == controller.identityGeneration
            ? builder(context)
            : AlertDialog(
                content: Text(context.l10n.studioPreviewUnavailable),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.l10n.closeTooltip),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _openSelfItem(BuildContext context) async {
    final isFile = item.kind == 'file';
    final name =
        item.data['filename']?.toString() ??
        (item.ref.isEmpty ? item.title : item.ref.split('/').last);
    final kind = previewKind(
      item.data['preview_v1'],
      name,
      'application/octet-stream',
    );
    final loader = isFile
        ? controller.loadSpaceFile(item)
        : controller.loadSelfItem(item.ref);
    await _showScopedDialog(
      context,
      (ctx) => AlertDialog(
        title: Text(item.title),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<StudioSelfItemContent>(
            future: loader,
            builder: (ctx, s) {
              if (s.hasError) {
                return Text(context.l10n.studioPreviewUnavailable);
              }
              if (!s.hasData) return const CircularProgressIndicator();
              final x = s.requireData;
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ArtifactReader(
                      kind: kind,
                      text: x.content,
                      truncated: x.truncated,
                    ),
                    if (isFile && !x.truncated)
                      TextButton(
                        key: const ValueKey('space-original'),
                        onPressed: () async {
                          final l10n = context.l10n;
                          if (!saver.available) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(l10n.artifactSaveUnavailable),
                              ),
                            );
                            return;
                          }
                          final ok = await saver.saveBytes(
                            filename: name,
                            mime: 'application/octet-stream',
                            bytes: utf8.encode(x.content),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? l10n.artifactSaved
                                      : l10n.artifactSaveCancelled,
                                ),
                              ),
                            );
                          }
                        },
                        child: Text(
                          Localizations.localeOf(ctx).languageCode == 'zh'
                              ? '保存原件'
                              : 'Save original',
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _openDiary(BuildContext context) async {
    final l10n = context.l10n;
    await _showTextReaderDialog(
      context,
      title: item.ref,
      load: () async {
        final detail = await controller.openDiary(item.ref);
        if (detail == null) return l10n.studioPreviewUnavailable;
        final header = [
          if (detail.title.trim().isNotEmpty) detail.title.trim(),
          if (detail.emotion != null && detail.emotion!.trim().isNotEmpty)
            detail.emotion!.trim(),
        ].join(' · ');
        return header.isEmpty ? detail.body : '$header\n\n${detail.body}';
      },
    );
  }

  Future<void> _openArtifact(BuildContext context) async {
    final l10n = context.l10n;
    final artifact = controller.resolveArtifact(item);
    if (artifact == null) return;
    final loader = controller.fetchArtifactBytes(artifact);
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    await _showScopedDialog(
      context,
      (ctx) => FutureBuilder<Uint8List>(
        future: loader,
        builder: (ctx, s) {
          final bytes = s.data;
          String? body;
          if (artifact.isTextLike && bytes != null) {
            try {
              body = utf8.decode(bytes);
            } on FormatException {
              body = null;
            }
          }
          return AlertDialog(
            title: Text(artifact.filename),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: s.hasError
                    ? Text(l10n.studioPreviewUnavailable)
                    : bytes == null
                    ? const CircularProgressIndicator()
                    : artifact.isImage
                    ? ChatImage(bytes: bytes)
                    : body == null
                    ? Text(
                        zh
                            ? '此文件没有可用的内置预览，可保存原件。'
                            : 'No built-in preview. Save the original instead.',
                      )
                    : ArtifactReader(text: body, kind: artifact.displayKind),
              ),
            ),
            actions: [
              if (bytes != null)
                TextButton(
                  onPressed: () async {
                    if (!saver.available) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.artifactSaveUnavailable)),
                      );
                      return;
                    }
                    final ok = await saver.saveBytes(
                      filename: artifact.filename,
                      mime: artifact.mime,
                      bytes: bytes,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? l10n.artifactSaved
                                : l10n.artifactSaveCancelled,
                          ),
                        ),
                      );
                    }
                  },
                  child: Text(zh ? '保存原件' : 'Save original'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showTextReaderDialog(
    BuildContext context, {
    required String title,
    required Future<String> Function() load,
  }) async {
    final l10n = context.l10n;
    final future = load();
    await _showScopedDialog(
      context,
      (dialogContext) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: serif(c, 15, color: c.ink1, weight: FontWeight.w600),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<String>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 100,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError || snapshot.data == null) {
                return Text(
                  l10n.studioPreviewUnavailable,
                  style: mono(c, 12, color: c.ink3),
                );
              }
              return SingleChildScrollView(
                child: SelectableText(
                  snapshot.data!,
                  style: mono(c, 12, color: c.ink1).copyWith(height: 1.6),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.closeTooltip),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final checklist = item.asChecklist();
    final table = checklist == null ? item.asTable() : null;
    final artifact = controller.resolveArtifact(item);
    final typeLabel = _typeLabel(l10n);
    final displayTitle = item.title.isNotEmpty ? item.title : typeLabel;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: c.surfaceDeep,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.surfaceEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon(), size: 18, color: c.character),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  displayTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: serif(c, 14.5, color: c.ink1, weight: FontWeight.w600),
                ),
              ),
              if (typeLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    typeLabel,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: mono(c, 10, color: c.ink3),
                  ),
                ),
              ],
            ],
          ),
          if (item.kind == 'note' && item.noteText.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.noteText.trim(),
              style: serif(c, 13, color: c.ink2).copyWith(height: 1.65),
            ),
          ],
          if (checklist != null) ...[
            const SizedBox(height: 8),
            for (final entry in checklist)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      entry.done
                          ? Icons.check_box_outlined
                          : Icons.check_box_outline_blank,
                      size: 16,
                      color: entry.done ? c.character : c.ink3,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.text,
                        style: mono(c, 12, color: entry.done ? c.ink3 : c.ink1)
                            .copyWith(
                              decoration: entry.done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (table != null) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 30,
                dataRowMaxHeight: 42,
                columnSpacing: 16,
                columns: [
                  for (final col in table.columns)
                    DataColumn(
                      label: Text(
                        col,
                        style: mono(
                          c,
                          11,
                          color: c.ink3,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
                rows: [
                  for (final row in table.rows)
                    DataRow(
                      cells: [
                        for (var i = 0; i < table.columns.length; i++)
                          DataCell(
                            Text(
                              i < row.length ? row[i] : '',
                              style: mono(c, 11.5, color: c.ink1),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
          if (item.kind == 'widget' &&
              item.widgetKind == 'structured' &&
              checklist == null &&
              table == null &&
              item.data['value'] != null) ...[
            const SizedBox(height: 8),
            Text(
              const JsonEncoder.withIndent('  ').convert(item.data['value']),
              style: mono(c, 11, color: c.ink2).copyWith(height: 1.5),
            ),
          ],
          if (item.kind == 'file' ||
              (item.kind == 'self_ref' && item.ref.isNotEmpty)) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openSelfItem(context),
              icon: const Icon(Icons.visibility_outlined, size: 15),
              label: Text(l10n.studioOpenContent),
            ),
          ] else if (item.kind == 'diary_ref' &&
              item.ref.isNotEmpty &&
              controller.loadDiaryEntry != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openDiary(context),
              icon: const Icon(Icons.menu_book_outlined, size: 15),
              label: Text(l10n.studioOpenContent),
            ),
          ] else if (artifact != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openArtifact(context),
              icon: Icon(
                artifact.isImage
                    ? Icons.image_outlined
                    : Icons.visibility_outlined,
                size: 15,
              ),
              label: Text(l10n.studioOpenContent),
            ),
          ],
        ],
      ),
    );
  }
}
