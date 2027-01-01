import 'package:flutter/material.dart';

import '../controllers/dream_rpg_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import '../models/dream_rpg_models.dart';
import 'common_widgets.dart';

/// Narrow-screen RPG Dream view using a segmented lane switcher (Character /
/// Host) while keeping shared entries visible in both views.
class DreamRpgView extends StatefulWidget {
  const DreamRpgView({
    super.key,
    required this.c,
    required this.controller,
    this.suggestion,
    this.opening,
    this.refreshDream,
    this.retryOpening,
    this.sessionSettings,
    required this.onOpenDrawer,
    required this.onWake,
    this.onOpenBook,
    this.profileDisplayName = '',
  });

  final YxPalette c;
  final DreamRpgController controller;
  final Map<String, dynamic>? suggestion;
  final String? opening;
  final VoidCallback? refreshDream;
  final VoidCallback? retryOpening;
  final VoidCallback? sessionSettings;
  final VoidCallback onOpenDrawer;
  final VoidCallback onWake;
  final VoidCallback? onOpenBook;
  final String profileDisplayName;

  @override
  State<DreamRpgView> createState() => _DreamRpgViewState();
}

class _DreamRpgViewState extends State<DreamRpgView> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  DreamRpgController get _ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_syncDraft);
    if (_ctrl.session == null && !_ctrl.loading) {
      _ctrl.load();
    }
  }

  @override
  void didUpdateWidget(covariant DreamRpgView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.opening == 'pending' && widget.opening == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ctrl.load();
      });
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_syncDraft);
      widget.controller.addListener(_syncDraft);
      _input.text = widget.controller.currentDraft;
      if (widget.controller.session == null && !widget.controller.loading) {
        widget.controller.load();
      }
    }
  }

  int? _observedRevision;
  void _syncDraft() {
    final revision = _ctrl.session?.sceneRevision;
    if (revision != null && _observedRevision != revision) {
      _observedRevision = revision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.refreshDream?.call();
      });
    }
    final desired = _ctrl.currentDraft;
    if (_input.text != desired && !_ctrl.submitting) {
      _input.value = TextEditingValue(
        text: desired,
        selection: TextSelection.collapsed(offset: desired.length),
      );
    }
  }

  @override
  void dispose() {
    _ctrl.removeListener(_syncDraft);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _input.text.trim();
    if (text.isEmpty || _ctrl.isReadOnly || _ctrl.submitting) return;
    _ctrl.setDraft(text);
    final ok = await _ctrl.submitTurn(text);
    if (ok && mounted) {
      _input.text = _ctrl.currentDraft;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  Future<void> _showCorrectionDialog([RpgEntry? target]) async {
    final controller = _ctrl;
    final roundId = target == null
        ? _ctrl.session?.activeRoundId
        : _ctrl.roundFor(target);
    if (roundId == null || roundId.isEmpty || _ctrl.isReadOnly) return;
    var op = 'clarify';
    var note = '';
    final l = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: widget.c.surface,
          title: Text(l.dreamRpgCorrectionTitle, style: serif(widget.c, 18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (target != null)
                Text(
                  target.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              DropdownButton<String>(
                dropdownColor: widget.c.surface,
                style: serif(widget.c, 14, color: widget.c.ink1),
                value: op,
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: 'clarify',
                    child: Text(l.dreamRpgOpClarify),
                  ),
                  DropdownMenuItem(
                    value: 'retcon',
                    child: Text(l.dreamRpgOpRetcon),
                  ),
                  DropdownMenuItem(
                    value: 'branch',
                    child: Text(l.dreamRpgOpBranch),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => op = value);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                style: serif(widget.c, 14, color: widget.c.ink1),
                onChanged: (value) => note = value,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: l.dreamRpgCorrectionHint,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(l.cancelAction),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: Text(l.saveAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted && identical(controller, _ctrl)) {
      await _ctrl.submitCorrection(
        operation: op,
        targetRoundId: roundId,
        text: note,
      );
    }
  }

  String? _noticeText(BuildContext context) {
    final l = context.l10n;
    return switch (_ctrl.noticeCode) {
      RpgErrorCodes.revisionConflict => l.dreamRpgRevisionConflict,
      RpgErrorCodes.idempotencyConflict => l.dreamRpgRetryConflict,
      RpgErrorCodes.dreamIdMismatch => l.dreamRpgSessionReloaded,
      RpgErrorCodes.sessionUncertain => l.dreamRpgReadOnlyNotice,
      RpgErrorCodes.kpOutputInvalid ||
      RpgErrorCodes.kpTimeout ||
      RpgErrorCodes.kpUnavailable => l.dreamRpgHostUnavailable,
      'partial' => l.dreamRpgPartialTurn,
      RpgErrorCodes.notActive => l.dreamRpgNotActive,
      null => null,
      _ => l.dreamNetworkRetry,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final l = context.l10n;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final visible = _ctrl.entriesForLane(_ctrl.activeLane);
        final notice = _noticeText(context);
        return Column(
          children: [
            Container(
              color: c.characterDeep,
              padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
              child: Row(
                children: [
                  YxIconButton(
                    c: c,
                    icon: Icons.menu_rounded,
                    onPressed: widget.onOpenDrawer,
                    onDark: true,
                    tooltip: l.drawerTooltip,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.profileDisplayName.isEmpty
                          ? l.dreamModeRpgTitle
                          : '${widget.profileDisplayName} · ${l.dreamModeRpgTitle}',
                      style: serif(
                        c,
                        17,
                        color: c.characterOn,
                        weight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.onOpenBook != null)
                    YxIconButton(
                      c: c,
                      icon: Icons.auto_stories_outlined,
                      onPressed: widget.onOpenBook!,
                      onDark: true,
                      tooltip: l.dreamBook,
                    ),
                  IconButton(
                    onPressed: _ctrl.busy ? null : () => _ctrl.load(),
                    icon: Icon(
                      Icons.refresh_rounded,
                      color: c.characterOn,
                      size: 20,
                    ),
                    tooltip: l.capabilityRefreshTooltip,
                  ),
                  OutlinedButton(
                    onPressed: widget.onWake,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.characterOn,
                      side: BorderSide(
                        color: c.characterOn.withValues(alpha: 0.4),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(l.dreamWakeAction),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'character',
                    icon: const Icon(Icons.person_outline_rounded, size: 16),
                    label: Text(l.dreamRpgLaneCharacter),
                  ),
                  ButtonSegment(
                    value: 'kp',
                    icon: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(l.dreamRpgLaneHost),
                  ),
                ],
                selected: {_ctrl.activeLane},
                onSelectionChanged: (set) {
                  if (set.isNotEmpty) {
                    _ctrl.setDraft(_input.text);
                    _ctrl.selectLane(set.first);
                    _input.text = _ctrl.currentDraft;
                  }
                },
              ),
            ),
            if (_ctrl.isReadOnly && !_ctrl.loading)
              _banner(c, l.dreamRpgReadOnlyNotice),
            if (_ctrl.partialRead) _banner(c, l.dreamRpgPartialRead),
            if (notice != null && notice != l.dreamRpgReadOnlyNotice)
              _banner(
                c,
                notice,
                actionLabel: _ctrl.canRetryPending ? l.retryAction : null,
                onAction: _ctrl.canRetryPending ? _ctrl.retryPending : null,
              ),
            Expanded(
              child: _ctrl.loading && visible.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                      children: [
                        if (_ctrl.scene.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              _ctrl.scene.entries
                                  .where(
                                    (e) => const {
                                      'location',
                                      'time',
                                      'weather',
                                      'summary',
                                      'description',
                                      'atmosphere',
                                      'objective',
                                      'place',
                                      'scene',
                                      'situation',
                                    }.contains(e.key),
                                  )
                                  .map((e) => e.value)
                                  .join(' · '),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: serif(c, 14, color: c.ink2),
                            ),
                          ),
                        if (_ctrl.hasMore)
                          Center(
                            child: TextButton(
                              onPressed: _ctrl.loadingMore
                                  ? null
                                  : _ctrl.loadEarlier,
                              child: Text(l.dreamRpgLoadEarlier),
                            ),
                          ),
                        if (visible.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Center(
                              child: Text(
                                l.dreamRpgEmptyLane,
                                style: serif(c, 14, color: c.ink3),
                              ),
                            ),
                          ),
                        for (final entry in visible)
                          _RpgEntryCard(
                            key: ValueKey('rpg-entry-${entry.entryId}'),
                            c: c,
                            entry: entry,
                            onCorrect:
                                !_ctrl.busy &&
                                    !_ctrl.isReadOnly &&
                                    _ctrl.roundFor(entry) != null
                                ? () => _showCorrectionDialog(entry)
                                : null,
                          ),
                      ],
                    ),
            ),
            if (!_ctrl.busy &&
                !_ctrl.isReadOnly &&
                _ctrl.currentDraft.isEmpty &&
                widget.suggestion?['revision'] ==
                    _ctrl.session?.sceneRevision &&
                widget.suggestion?['text'] is String)
              TextButton(
                onPressed: () {
                  if (_input.text.isEmpty) {
                    _ctrl.setDraft(widget.suggestion!['text'] as String);
                  }
                },
                child: Text(
                  widget.suggestion!['text'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.surfaceEdge)),
                ),
                child: Row(
                  children: [
                    if (widget.opening == 'retry')
                      IconButton(
                        onPressed: widget.retryOpening,
                        icon: const Icon(Icons.refresh),
                      ),
                    if (widget.sessionSettings != null)
                      IconButton(
                        onPressed: widget.sessionSettings,
                        icon: const Icon(Icons.tune),
                      ),
                    if (!_ctrl.isReadOnly &&
                        _ctrl.session?.activeRoundId != null)
                      IconButton(
                        onPressed: _ctrl.busy
                            ? null
                            : () => _showCorrectionDialog(),
                        icon: Icon(Icons.edit_note_rounded, color: c.ink2),
                        tooltip: l.dreamRpgCorrectionTitle,
                      ),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('rpg-composer-input'),
                        controller: _input,
                        enabled: !_ctrl.isReadOnly && !_ctrl.submitting,
                        minLines: 1,
                        maxLines: 4,
                        onChanged: _ctrl.setDraft,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: _ctrl.activeLane == 'kp'
                              ? l.dreamRpgHostInputHint
                              : l.dreamRpgCharacterInputHint,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: c.surfaceEdge),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      key: const ValueKey('rpg-composer-send'),
                      onPressed: _ctrl.isReadOnly || _ctrl.busy
                          ? null
                          : _submit,
                      icon: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _banner(
    YxPalette c,
    String text, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: c.surfaceSoft,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: c.surfaceEdge),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: serif(c, 12.5, color: c.ink2)),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    ),
  );
}

class _RpgEntryCard extends StatelessWidget {
  const _RpgEntryCard({
    super.key,
    required this.c,
    required this.entry,
    this.onCorrect,
  });
  final VoidCallback? onCorrect;

  final YxPalette c;
  final RpgEntry entry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final shared = entry.lane == 'shared';
    final label = entry.kind == 'user_action'
        ? l.dreamBookMe
        : switch (entry.lane) {
            'kp' => l.dreamRpgLaneHost,
            'shared' => l.dreamRpgLaneShared,
            _ => l.dreamRpgLaneCharacter,
          };
    return GestureDetector(
      onLongPress: onCorrect,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: shared
              ? c.characterSoft.withValues(alpha: 0.45)
              : c.surfaceSoft.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.surfaceEdge.withValues(alpha: 0.7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(label, style: mono(c, 10.5, color: c.ink3)),
                ),
                if (onCorrect != null && entry.kind == 'user_action')
                  IconButton(
                    tooltip: l.dreamRpgCorrectionTitle,
                    onPressed: onCorrect,
                    icon: Icon(Icons.edit_note_rounded, color: c.ink2),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            // Strictly plain text; never execute <C>...</C> or arbitrary markup.
            SelectableText(
              entry.kind == 'user_action'
                  ? entry.content
                  : dreamReadingText(entry.content),
              style: serif(c, 14.5, color: c.ink1).copyWith(height: 1.55),
            ),
          ],
        ),
      ),
    );
  }
}
