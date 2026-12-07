import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/memory_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import '../models/memory_models.dart';
import 'common_widgets.dart';
import 'life_section_shell.dart';

/// Memory content of the life section. The shared shell owns navigation;
/// standalone usage keeps the same five-way bar.
class LifeHubPage extends StatefulWidget {
  const LifeHubPage({
    super.key,
    required this.c,
    required this.onRoute,
    required this.moodSummary,
    this.memoryController,
  });

  final YxPalette c;
  final ValueChanged<AppRoute> onRoute;
  final String moodSummary;
  final MemoryController? memoryController;

  @override
  State<LifeHubPage> createState() => _LifeHubPageState();
}

class _LifeHubPageState extends State<LifeHubPage> {
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    final ctrl = widget.memoryController;
    if (ctrl != null && !ctrl.loaded && !ctrl.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(ctrl.load(silent: true));
      });
    }
  }

  String _formatDate(BuildContext context, DateTime? at) {
    if (at == null) return '';
    return MaterialLocalizations.of(context).formatMediumDate(at);
  }

  IconData _momentIcon(String kind) => switch (kind) {
    'diary' => Icons.menu_book_outlined,
    'artifact' => Icons.auto_awesome_outlined,
    'space' => Icons.auto_awesome_mosaic_outlined,
    _ => Icons.circle_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (!LifeSectionShell.isEmbedded(context))
          LifeNavigationBar(c: widget.c, route: AppRoute.lifeHub, onRoute: widget.onRoute),
        Expanded(
          child: widget.memoryController == null
              ? _fallbackBody(context)
              : AnimatedBuilder(
                  animation: widget.memoryController!,
                  builder: (context, _) => _memoryBody(
                    context,
                    widget.memoryController!,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _fallbackBody(BuildContext context) {
    final l10n = context.l10n;
    final c = widget.c;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      children: [
        _card(
          c,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.lifeMemoryTab,
                style: serif(c, 15, color: c.ink1, weight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              if (widget.moodSummary.isNotEmpty)
                Text(widget.moodSummary, style: mono(c, 11, color: c.ink2)),
              const SizedBox(height: 6),
              Text(l10n.lifeMemoryEmpty, style: mono(c, 11, color: c.ink3)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _memoryBody(BuildContext context, MemoryController ctrl) {
    final l10n = context.l10n;
    final c = widget.c;
    final note = ctrl.diaryNote ??
        (widget.moodSummary.trim().isNotEmpty ? widget.moodSummary.trim() : null);
    final visibleMemories = ctrl.memories
        .take(_expanded ? 30 : 3)
        .toList(growable: false);

    return RefreshIndicator(
      onRefresh: () => ctrl.load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _card(
            c,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.lifeMemoryNoteTitle,
                        style: serif(
                          c,
                          15,
                          color: c.ink1,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: ctrl.loading ? null : () => ctrl.load(),
                      tooltip: l10n.retryAction,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.refresh, size: 17, color: c.ink3),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  note ?? l10n.lifeMemoryNoteEmpty,
                  style: serif(
                    c,
                    13,
                    color: note != null ? c.ink2 : c.ink3,
                  ).copyWith(height: 1.6),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _statBox(
                        c,
                        value: ctrl.loaded ? '${ctrl.todayCount}' : '—',
                        label: l10n.lifeMemoryTodayCount,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _statBox(
                        c,
                        value: ctrl.loaded ? '${ctrl.diaryCount}' : '—',
                        label: l10n.lifeMemoryDiaryCount,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (ctrl.moments.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card(
              c,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.lifeMomentsTodayTitle,
                    style: serif(
                      c,
                      15,
                      color: c.ink1,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final moment in ctrl.moments)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _momentIcon(moment.kind),
                            size: 16,
                            color: c.character,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (moment.title.isNotEmpty)
                                  Text(
                                    moment.title,
                                    style: serif(
                                      c,
                                      13,
                                      color: c.ink1,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                if (moment.summary.isNotEmpty)
                                  Text(
                                    moment.summary,
                                    style: mono(c, 11, color: c.ink2),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          _card(
            c,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.lifeMemoryRecentTitle,
                  style: serif(c, 15, color: c.ink1, weight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                if (ctrl.loading && !ctrl.loaded)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (ctrl.error != null && ctrl.memories.isEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.lifeMemoryLoadFailed,
                        style: mono(c, 11.5, color: c.ink3),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => ctrl.load(),
                        child: Text(l10n.retryAction),
                      ),
                    ],
                  )
                else if (ctrl.memories.isEmpty)
                  Text(
                    l10n.lifeMemoryNone,
                    style: mono(c, 11.5, color: c.ink3),
                  )
                else ...[
                  for (var i = 0; i < visibleMemories.length; i++)
                    _memoryRow(context, c, visibleMemories[i], isLast: i == visibleMemories.length - 1),
                  if (ctrl.memories.length > 3) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      child: Text(
                        _expanded
                            ? l10n.lifeMemoryShowLess
                            : l10n.lifeMemoryShowMore,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _memoryRow(
    BuildContext context,
    YxPalette c,
    MemorySummary item, {
    required bool isLast,
  }) {
    final l10n = context.l10n;
    final date = _formatDate(context, item.at);
    final sourceLabel = item.source == 'mid-term'
        ? l10n.lifeMemorySourceMidTerm
        : l10n.lifeMemorySourceEpisodic;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: isLast
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: c.surfaceEdge)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.summary,
            style: serif(c, 13, color: c.ink1).copyWith(height: 1.6),
          ),
          const SizedBox(height: 4),
          Text(
            date.isEmpty ? sourceLabel : '$date · $sourceLabel',
            style: mono(c, 10, color: c.ink3),
          ),
        ],
      ),
    );
  }

  Widget _statBox(
    YxPalette c, {
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.surfaceEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: serif(c, 17, color: c.ink1, weight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(label, style: mono(c, 10, color: c.ink3)),
        ],
      ),
    );
  }

  Widget _card(YxPalette c, {required Widget child}) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: c.surfaceDeep,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: c.surfaceEdge),
    ),
    child: child,
  );
}
