import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'common_widgets.dart';

/// Lightweight interactive scene card rendered for solo sandbox/world-cast
/// dreams. Strictly avoids exposing tokens, turn IDs, or internal stage codes.
class DreamSceneCardView extends StatelessWidget {
  const DreamSceneCardView({
    super.key,
    required this.c,
    required this.card,
    required this.busy,
    this.notice,
    required this.onChoice,
    this.onSave,
  });

  final YxPalette c;
  final DreamSceneCard card;
  final bool busy;
  final String? notice;
  final ValueChanged<DreamSceneChoice> onChoice;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final headerParts = [
      if (card.chapter.isNotEmpty) card.chapter,
      if (card.location.isNotEmpty) card.location,
      if (card.time.isNotEmpty) card.time,
    ];
    final noticeText = switch (notice) {
      'saved' => l.dreamSceneSaved,
      'expired' => l.dreamSceneChoiceExpired,
      'pace_failed' => l.dreamPaceUpdatedFailed,
      _ => null,
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceSoft.withValues(alpha: 0.78),
        border: Border.all(color: c.surfaceEdge.withValues(alpha: 0.75)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (headerParts.isNotEmpty || (card.canSave && onSave != null))
            Row(
              children: [
                if (headerParts.isNotEmpty)
                  Expanded(
                    child: Text(
                      headerParts.join(' · '),
                      style: serif(
                        c,
                        13.5,
                        color: c.ink1,
                        weight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (card.canSave && onSave != null)
                  TextButton.icon(
                    onPressed: busy || !card.canSubmit ? null : onSave,
                    icon: const Icon(Icons.bookmark_border_rounded, size: 15),
                    label: Text(l.dreamSceneSave, style: serif(c, 12.5)),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
              ],
            ),
          if (card.status.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final item in card.status)
                  Text(
                    item.value.isEmpty
                        ? item.label
                        : '${item.label}：${item.value}',
                    style: mono(c, 11, color: c.ink2),
                  ),
              ],
            ),
          ],
          if (card.choices.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final choice in card.choices)
                  ActionChip(
                    key: ValueKey('dream-choice-${choice.id}'),
                    avatar: Icon(
                      choice.action == 'fill'
                          ? Icons.edit_outlined
                          : choice.action == 'state'
                          ? Icons.tune_rounded
                          : Icons.arrow_forward_rounded,
                      size: 14,
                      color: c.character,
                    ),
                    label: Text(
                      choice.label,
                      style: serif(c, 12.5, color: c.ink1),
                    ),
                    onPressed:
                        busy ||
                            (choice.action != 'fill' && !card.canSubmit)
                        ? null
                        : () => onChoice(choice),
                    backgroundColor: c.surface,
                    side: BorderSide(color: c.surfaceEdge),
                  ),
              ],
            ),
          ],
          if (noticeText != null) ...[
            const SizedBox(height: 6),
            Text(noticeText, style: serif(c, 12, color: c.ink2)),
          ],
        ],
      ),
    );
  }
}

/// Collapsible story pace, symbolic anchors, and endings summary strip.
class DreamScenarioStrip extends StatelessWidget {
  const DreamScenarioStrip({
    super.key,
    required this.c,
    required this.state,
    required this.paceBusy,
    required this.onChangePace,
    this.onOpenBook,
  });

  final YxPalette c;
  final DreamState state;
  final bool paceBusy;
  final void Function(String mode, bool paused) onChangePace;
  final VoidCallback? onOpenBook;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final pace = state.scenario?.pace;
    final totalEndings = state.galleries.fold<int>(
      0,
      (sum, item) => sum + item.unlockedEndings,
    );
    final completed = state.scenario?.completed == true;
    final hasAnchors = state.symbolicAnchors.isNotEmpty;
    if (pace == null && !completed && totalEndings == 0 && !hasAnchors) {
      return const SizedBox.shrink();
    }

    String paceLabel(String mode) => switch (mode) {
      'free' => l.dreamPaceFree,
      'strict' => l.dreamPaceStrict,
      _ => l.dreamPaceGuided,
    };

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (completed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                l.dreamScenarioCompleted,
                style: serif(c, 13, color: c.character),
              ),
            ),
          if (pace != null)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.dreamPaceLabel, style: mono(c, 11, color: c.ink3)),
                for (final mode in const ['free', 'guided', 'strict'])
                  ChoiceChip(
                    key: ValueKey('dream-pace-$mode'),
                    label: Text(paceLabel(mode), style: serif(c, 12)),
                    selected: !pace.paused && pace.mode == mode,
                    onSelected: paceBusy
                        ? null
                        : (_) => onChangePace(mode, false),
                  ),
                FilterChip(
                  key: const ValueKey('dream-pace-pause'),
                  label: Text(
                    pace.paused ? l.dreamPaceResume : l.dreamPacePause,
                    style: serif(c, 12),
                  ),
                  selected: pace.paused,
                  onSelected: paceBusy
                      ? null
                      : (value) => onChangePace(pace.mode, value),
                ),
              ],
            ),
          if (hasAnchors) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final anchor in state.symbolicAnchors)
                  YxTag(c: c, text: anchor),
              ],
            ),
          ],
          if (totalEndings > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  l.dreamGallerySummary(totalEndings),
                  style: mono(c, 11, color: c.ink2),
                ),
                if (onOpenBook != null) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: onOpenBook,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(l.dreamBook, style: serif(c, 12.5)),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
