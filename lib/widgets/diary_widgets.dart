import 'reference_layout_shell.dart';
import 'life_section_shell.dart';
import 'reference_collection_widgets.dart';
import 'conversation_presentation.dart';
import '../models/ui_layout.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import '../controllers/diary_controller.dart';
import '../models/app_models.dart';

import '../widgets/common_widgets.dart';

class DiaryPage extends StatefulWidget {
  const DiaryPage({
    super.key,
    required this.c,
    required this.profileDisplayName,
    required this.controller,
    required this.onBack,
  });

  final YxPalette c;
  final String profileDisplayName;
  final DiaryController controller;
  List<DiaryListItem> get entries => controller.entries;
  bool get loading => controller.loading;
  bool get loaded => controller.loaded;
  String? get error => controller.error;
  Future<void> onRefresh({bool silent = false}) =>
      controller.load(silent: silent);
  Future<DiaryDetail> onLoadEntry(String date) => controller.loadEntry(date);
  final VoidCallback onBack;

  @override
  State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  bool _showTools = false;
  String _query = '';
  String _filter = '全部';

  @override
  void initState() {
    super.initState();
    if (!widget.loaded && !widget.loading) {
      unawaited(widget.onRefresh(silent: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final layout = ConversationPresentation.dailyOf(context);
    final reference = hasReferenceShell(layout);
    final emotions = [
      '全部',
      ...{
        for (final entry in widget.entries)
          if (entry.emotion != null && entry.emotion!.trim().isNotEmpty)
            entry.emotion!,
      },
    ];
    if (!emotions.contains(_filter)) _filter = '全部';
    final filtered = widget.entries.where((entry) {
      if (_filter != '全部' && entry.emotion != _filter) return false;
      if (_query.trim().isEmpty) return true;
      final blob = '${entry.title} ${entry.date} ${entry.emotion ?? ''}'
          .toLowerCase();
      return blob.contains(_query.trim().toLowerCase());
    }).toList();
    return Column(
      children: [
        if (reference)
          ReferenceCollectionTitle(
            c: widget.c,
            title: layout == DailyLayout.letter
                ? l10n.referenceDiaryTitle
                : l10n.referenceFragmentsTitle,
            action: IconButton(
              onPressed: () => setState(() => _showTools = !_showTools),
              tooltip: l10n.diarySearchHint,
              icon: Icon(Icons.search, color: widget.c.ink3),
            ),
          )
        else if (!LifeSectionShell.isEmbedded(context))
          PageHeader(
            c: widget.c,
            title: l10n.diaryTitle,
            eyebrow: l10n.diaryEyebrow(widget.profileDisplayName),
            onBack: widget.onBack,
            trailing: widget.loading
                ? l10n.syncingStatus
                : widget.loaded
                ? '${filtered.length}/${widget.entries.length}'
                : l10n.diaryTitle,
          ),
        if (!reference || _showTools)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            color: widget.c.surfaceSoft,
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              style: mono(widget.c, 12),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search_rounded, color: widget.c.ink3),
                hintText: reference ? null : l10n.diarySearchHint,
                hintStyle: mono(widget.c, 12, color: widget.c.ink3),
                border: InputBorder.none,
              ),
            ),
          ),
        if (!reference || _showTools)
          Container(
            padding: const EdgeInsets.all(10),
            width: double.infinity,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mood in emotions)
                  ChoiceChip(
                    label: Text(mood == '全部' ? l10n.diaryAllFilter : mood),
                    selected: _filter == mood,
                    onSelected: (_) => setState(() => _filter = mood),
                  ),
                ActionChip(
                  avatar: widget.loading
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: widget.c.character,
                          ),
                        )
                      : const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(l10n.refreshAction),
                  onPressed: widget.loading
                      ? null
                      : () => unawaited(widget.onRefresh()),
                ),
              ],
            ),
          ),
        Expanded(child: _buildBody(filtered)),
      ],
    );
  }

  Widget _buildBody(List<DiaryListItem> filtered) {
    if (widget.error != null && !widget.loaded) {
      return DiaryEmptyState(
        c: widget.c,
        icon: Icons.cloud_off_outlined,
        text: widget.error!,
        actionLabel: context.l10n.retryAction,
        onAction: () => unawaited(widget.onRefresh()),
      );
    }
    if (widget.loading && !widget.loaded) {
      return DiaryEmptyState(
        c: widget.c,
        icon: Icons.hourglass_empty_rounded,
        text: context.l10n.diaryLoadingList,
      );
    }
    if (filtered.isEmpty) {
      return DiaryEmptyState(
        c: widget.c,
        icon: Icons.menu_book_outlined,
        text: widget.entries.isEmpty
            ? context.l10n.diaryEmpty
            : context.l10n.diaryNoResults,
      );
    }
    return RefreshIndicator(
      color: widget.c.character,
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        cacheExtent: 200,
        itemCount: filtered.length + (widget.error == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (widget.error != null && index == 0) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                context.l10n.diaryRecentRefreshError(widget.error!),
                style: mono(widget.c, 10.5, color: widget.c.danger),
              ),
            );
          }
          final i = index - (widget.error == null ? 0 : 1);
          final entry = filtered[i];
          if (hasReferenceShell(ConversationPresentation.dailyOf(context))) {
            return ReferenceDiaryCard(
              key: ValueKey(entry.date),
              c: widget.c,
              entry: entry,
              index: i,
              layout: ConversationPresentation.dailyOf(context),
              loadDetail: widget.onLoadEntry,
              onTap: () => _openEntry(entry),
            );
          }
          return DiaryCard(
            c: widget.c,
            entry: entry,
            onTap: () => _openEntry(entry),
          );
        },
      ),
    );
  }

  void _openEntry(DiaryListItem entry) {
    showDialog<void>(
      context: context,
      builder: (_) =>
          DiaryDialog(c: widget.c, item: entry, loadEntry: widget.onLoadEntry),
    );
  }
}

class DiaryCard extends StatelessWidget {
  const DiaryCard({
    super.key,
    required this.c,
    required this.entry,
    required this.onTap,
  });

  final YxPalette c;
  final DiaryListItem entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: c.surfaceSoft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.surfaceEdge.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _formatDiaryDate(context, entry.date),
                    style: mono(c, 11, color: c.ink3),
                  ),
                ),
                if (entry.emotion != null) ...[
                  const SizedBox(width: 6),
                  YxTag(c: c, text: entry.emotion!, variant: 'warm'),
                ],
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: c.ink4, size: 20),
              ],
            ),
            Text(entry.title, style: serif(c, 17, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class DiaryDialog extends StatelessWidget {
  const DiaryDialog({
    super.key,
    required this.c,
    required this.item,
    required this.loadEntry,
  });

  final YxPalette c;
  final DiaryListItem item;
  final Future<DiaryDetail> Function(String date) loadEntry;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.surfaceEdge),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              color: c.characterDeep,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatDiaryDate(context, item.date),
                      style: mono(
                        c,
                        10,
                        color: c.characterOn.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  IconButton(
                    color: c.characterOn,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: FutureBuilder<DiaryDetail>(
                future: loadEntry(item.date),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        context.l10n.loadingStatus,
                        style: mono(c, 12, color: c.ink3),
                      ),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.l10n.loadFailedMessage(
                          snapshot.error?.toString() ?? context.l10n.noData,
                        ),
                        style: serif(c, 14, color: c.danger),
                      ),
                    );
                  }
                  final entry = snapshot.data!;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (entry.emotion != null)
                          YxTag(c: c, text: entry.emotion!, variant: 'warm'),
                        const SizedBox(height: 12),
                        Text(
                          entry.title,
                          style: serif(c, 22, weight: FontWeight.w600),
                        ),
                        const SizedBox(height: 12),
                        for (final block in _diaryBodyBlocks(entry.body))
                          DiaryBodyBlock(c: c, text: block),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiaryBodyBlock extends StatelessWidget {
  const DiaryBodyBlock({super.key, required this.c, required this.text});

  final YxPalette c;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Text(
          text.substring(3),
          style: serif(c, 17, weight: FontWeight.w600),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: serif(c, 15.5)),
    );
  }
}

class DiaryEmptyState extends StatelessWidget {
  const DiaryEmptyState({
    super.key,
    required this.c,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final YxPalette c;
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c.ink4, size: 30),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: serif(
                c,
                14,
                color: c.ink3,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatDiaryDate(BuildContext context, String date) {
  final parts = date.split('-');
  if (parts.length != 3) return date;
  final month = int.tryParse(parts[1]) ?? 0;
  final day = int.tryParse(parts[2]) ?? 0;
  if (month <= 0 || day <= 0) return date;
  final parsed = DateTime.tryParse(date);
  if (parsed == null) return date;
  return MaterialLocalizations.of(context).formatFullDate(parsed);
}

List<String> _diaryBodyBlocks(String body) {
  return body
      .split(RegExp(r'\n\s*\n+'))
      .map((block) => block.trim())
      .where((block) => block.isNotEmpty)
      .toList(growable: false);
}
