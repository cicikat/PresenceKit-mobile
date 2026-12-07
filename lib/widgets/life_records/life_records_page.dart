// Life-records widget split from life_records_widgets.dart (Phase 3).
// Bodies are verbatim; shared private helpers and the thumbnail widget
// were renamed public because Dart privates cannot cross libraries.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../controllers/life_records_controller.dart';
import '../../services/app_settings_store.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../models/life_record.dart';
import '../common_widgets.dart';
import '../life_section_shell.dart';
import '../../controllers/finance_controller.dart';
import '../finance_widgets.dart';
import 'life_record_editor.dart';
import 'life_record_thumbnail.dart';
import 'life_records_common.dart';

class LifeRecordsPage extends StatefulWidget {
  const LifeRecordsPage({
    super.key,
    required this.c,
    required this.controller,
    required this.onBack,
  });
  final YxPalette c;
  final LifeRecordsController controller;
  final VoidCallback onBack;
  @override
  State<LifeRecordsPage> createState() => _LifeRecordsPageState();
}

class _LifeRecordsPageState extends State<LifeRecordsPage> {
  LifeRecordsController get controller => widget.controller;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    if (controller.available) {
      unawaited(controller.search());
      unawaited(_recover());
    }
  }

  Future<void> _recover() async {
    try {
      final lost = await ImagePicker().retrieveLostData();
      if (lost.files?.isNotEmpty == true && mounted) {
        await _openFile(lost.files!.first, controller.realm);
      } else if (lost.exception != null && mounted) {
        _message(context.l10n.lifeCaptureFailed);
      }
    } catch (_) {
      if (mounted) _message(context.l10n.lifeCaptureFailed);
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pick(ImageSource source) async {
    final expected = controller.realm;
    setState(() => _picking = true);
    try {
      if (source == ImageSource.gallery && controller.available) {
        final bytes = await const AppSettingsStore().pickProfileImage();
        if (bytes != null && mounted) await _openBytes(bytes, expected);
        return;
      }
      final image = await ImagePicker().pickImage(
        source: source,
        requestFullMetadata: false,
      );
      if (image != null && mounted) await _openFile(image, expected);
    } catch (_) {
      if (mounted) _message(context.l10n.lifeCaptureFailed);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _openFile(XFile file, String expected) async {
    if (await file.length() > 10 * 1024 * 1024) {
      if (mounted) _message(context.l10n.lifeImageTooLarge);
      return;
    }
    await _openBytes(await file.readAsBytes(), expected);
  }

  Future<void> _openBytes(Uint8List bytes, String expected) async {
    if (!mounted) return;
    if (bytes.length > 10 * 1024 * 1024) {
      _message(context.l10n.lifeImageTooLarge);
      return;
    }
    final mime = _imageMime(bytes);
    if (mime == null) {
      _message(context.l10n.lifeImageFormat);
      return;
    }
    await _edit(null, image: bytes, mime: mime, expected: expected);
  }

  String? _imageMime(Uint8List bytes) {
    if (bytes.length < 12) return null;
    if (bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }

  Future<void> _edit(
    LifeRecord? record, {
    Uint8List? image,
    String? mime,
    String? expected,
  }) async {
    final realm = expected ?? controller.realm;
    if (record != null) {
      try {
        image = await controller.service.image(
          controller.origin(),
          controller.owner(),
          record.id,
        );
      } catch (_) {
        /* The structured record remains editable without a cached image. */
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Theme(
        data: lifeRecordTheme(Theme.of(context), widget.c),
        child: LifeRecordEditor(
          controller: controller,
          record: record,
          image: image,
          mime: mime,
          expectedRealm: realm,
        ),
      ),
    );
  }

  Future<void> _confirm(LifeRecord record, {bool conflict = false}) async {
    final l = context.l10n;
    final expected = controller.realm;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(conflict ? l.lifeAcceptServer : l.lifeDelete),
        content: Text(conflict ? l.lifeConflictHelp : l.lifeDeleteHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.lifeCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.lifeConfirm),
          ),
        ],
      ),
    );
    if (yes == true && controller.realm == expected) {
      if (conflict) {
        await controller.acceptServer(record.id);
      } else {
        await controller.delete(record.id);
      }
    }
  }

  Future<void> _dates() async {
    final dates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (dates != null && mounted) {
      controller.filters(
        from: LifeRecord.day(dates.start),
        to: LifeRecord.day(dates.end),
      );
      await controller.search();
    }
  }

  Future<void> _observe() async {
    await controller.observe();
    if (!mounted) return;
    final l = context.l10n;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.lifeQueue),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.lifePendingCount(controller.pendingCount)),
              Text(
                lifeStatus(
                  l,
                  controller.error ?? controller.syncState['status'] as String?,
                ),
              ),
              if (controller.syncState['last_ack'] is num)
                Text(
                  l.lifeLastAck(
                    DateTime.fromMillisecondsSinceEpoch(
                      (controller.syncState['last_ack'] as num).toInt(),
                    ).toLocal().toString(),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.lifeClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final l = context.l10n;
      final records = controller.visible;
      final themed = lifeRecordTheme(Theme.of(context), widget.c);
      return Theme(
        data: themed,
        child: DefaultTextStyle(
          style: serif(widget.c, 14).copyWith(height: 1.4),
          child: Column(
            children: [
              if (!LifeSectionShell.isEmbedded(context)) PageHeader(
                c: widget.c,
                title: l.lifeTitle,
                eyebrow: l.lifeSubtitle,
                onBack: widget.onBack,
                trailing: l.lifePendingCount(controller.pendingCount),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (LifeSectionShell.isEmbedded(context) && controller.pendingCount > 0)
                      Text(l.lifePendingCount(controller.pendingCount)),
                    ListTile(
                      leading: const Icon(
                        Icons.account_balance_wallet_outlined,
                      ),
                      title: Text(l.financeTitle),
                      subtitle: Text(l.financeEntryHint),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Theme(
                            data: themed,
                            child: FinancePage(
                              c: widget.c,
                              controller: FinanceController(
                                origin: controller.origin,
                                owner: controller.owner,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lifeStatus(
                              l,
                              controller.error ??
                                  controller.syncState['status'] as String?,
                            ),
                            style: serif(widget.c, 13),
                          ),
                        ),
                        IconButton(
                          tooltip: l.lifeSync,
                          onPressed: controller.busy || !controller.available
                              ? null
                              : () async {
                                  await controller.synchronize(manual: true);
                                  await controller.search();
                                },
                          icon: const Icon(Icons.sync),
                        ),
                        IconButton(
                          tooltip: l.lifeQueue,
                          onPressed: !controller.available ? null : _observe,
                          icon: const Icon(Icons.cloud_upload_outlined),
                        ),
                      ],
                    ),
                    if (!controller.available) Text(l.lifeAndroidOnly),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 72,
                            child: FilledButton.icon(
                              onPressed: !controller.available || _picking
                                  ? null
                                  : () => _pick(ImageSource.camera),
                              icon: const Icon(Icons.add_a_photo_outlined),
                              label: Text(l.lifeCamera),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 72,
                            child: OutlinedButton.icon(
                              onPressed: !controller.available || _picking
                                  ? null
                                  : () => _pick(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: Text(l.lifeGallery),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: InputDecoration(
                              hintText: l.lifeSearch,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              prefixIcon: IconButton(
                                tooltip: l.lifeSearch,
                                onPressed: controller.querying
                                    ? null
                                    : () => controller.search(),
                                icon: const Icon(Icons.search),
                              ),
                            ),
                            onChanged: (q) =>
                                controller.filters(query: q.trim()),
                            onSubmitted: (_) => controller.search(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: l.lifeDateRange,
                          onPressed: _dates,
                          icon: const Icon(Icons.calendar_month_outlined),
                        ),
                      ],
                    ),
                    if (controller.from.isNotEmpty)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${controller.from} ? ${controller.to}',
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              controller.filters(from: '', to: '');
                              unawaited(controller.search());
                            },
                            child: Text(l.lifeClearDates),
                          ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final category in ['', 'diet', 'bill', 'cart'])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(lifeCategory(l, category)),
                                backgroundColor: widget.c.surfaceSoft,
                                selectedColor: widget.c.surfaceEdge,
                                labelStyle: serif(widget.c, 12),
                                checkmarkColor: widget.c.ink1,
                                side: BorderSide(color: widget.c.surfaceEdge),
                                selected: controller.category == category,
                                onSelected: (_) {
                                  controller.filters(category: category);
                                  unawaited(controller.search());
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (controller.busy || controller.querying)
                      const LinearProgressIndicator(),
                    if (records.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Text(l.lifeEmpty),
                      ),
                    ...records.map(
                      (record) => Card(
                        elevation: 0,
                        color: widget.c.surfaceSoft,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: widget.c.surfaceEdge),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    record.date,
                                    style: mono(
                                      widget.c,
                                      10,
                                      color: widget.c.ink2,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      record.deleted
                                          ? l.lifeDeleting
                                          : record.conflict
                                          ? l.lifeConflict
                                          : record.failed
                                          ? l.lifeRejected
                                          : record.pending
                                          ? l.lifeQueued
                                          : switch (record.recognition) {
                                              'ready' => l.lifeRecognized,
                                              'failed' =>
                                                l.lifeRecognitionFailed,
                                              _ => l.lifeRecognizing,
                                            },
                                      textAlign: TextAlign.end,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: serif(
                                        widget.c,
                                        12,
                                        color:
                                            record.recognition == 'failed' ||
                                                record.failed ||
                                                record.conflict
                                            ? lifeReadableDanger(widget.c)
                                            : widget.c.ink2,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  LifeRecordThumbnail(
                                    key: ValueKey(
                                      '${controller.realm}/${record.id}/${record.revision}',
                                    ),
                                    controller: controller,
                                    record: record,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          lifeCategory(l, record.category),
                                          style: serif(
                                            widget.c,
                                            12,
                                            color: widget.c.ink2,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          record.title.isEmpty
                                              ? l.lifeUntitled
                                              : record.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: serif(
                                            widget.c,
                                            16,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        if (record.note.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              record.note,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: serif(
                                                widget.c,
                                                13,
                                                color: widget.c.ink2,
                                              ).copyWith(height: 1.4),
                                            ),
                                          ),
                                        if (record.items.isNotEmpty)
                                          Text(
                                            record.items
                                                .map(
                                                  (item) =>
                                                      [
                                                            item['name'],
                                                            item['quantity'],
                                                            item['unit'],
                                                            item['amount'],
                                                            item['currency'],
                                                          ]
                                                          .where(
                                                            (v) =>
                                                                v != null &&
                                                                v
                                                                    .toString()
                                                                    .isNotEmpty,
                                                          )
                                                          .join(' '),
                                                )
                                                .join(' / '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: serif(
                                              widget.c,
                                              12,
                                              color: widget.c.ink2,
                                            ).copyWith(height: 1.4),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 8,
                                  children: [
                                    if (!record.deleted && !record.conflict)
                                      TextButton(
                                        style: recordActionStyle(
                                          widget.c.ink1,
                                        ),
                                        onPressed: () => _edit(record),
                                        child: Text(l.lifeEdit),
                                      ),
                                    if (!record.deleted && !record.conflict)
                                      TextButton(
                                        style: recordActionStyle(
                                          lifeReadableDanger(widget.c),
                                        ),
                                        onPressed: () => _confirm(record),
                                        child: Text(l.lifeDelete),
                                      ),
                                    if (record.conflict)
                                      TextButton(
                                        style: recordActionStyle(
                                          widget.c.ink1,
                                        ),
                                        onPressed: () =>
                                            _confirm(record, conflict: true),
                                        child: Text(l.lifeAcceptServer),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (controller.cursor != null)
                      TextButton(
                        onPressed: controller.querying
                            ? null
                            : () => controller.search(more: true),
                        child: Text(l.lifeMore),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
