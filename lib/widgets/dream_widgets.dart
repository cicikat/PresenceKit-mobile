import 'reference_typography.dart';
import '../models/ui_layout.dart';
import '../models/dream_appearance.dart';
import 'dream_flow_surface.dart';
import 'dream_flow_chrome.dart';
import 'conversation_presentation.dart';
export 'dream_scene.dart';
import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/character_naming.dart';

import '../widgets/chat_widgets.dart';
import '../widgets/common_widgets.dart';

class DreamLeaveDialog extends StatelessWidget {
  const DreamLeaveDialog({
    super.key,
    required this.c,
    required this.retentionText,
  });

  final YxPalette c;
  final String? retentionText;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: c.surface,
        scrollable: true,
        title: Text(l10n.dreamLeaveTitle, style: serif(c, 18, color: c.ink1)),
        content: Text(
          retentionText ?? l10n.dreamStayFallback,
          style: serif(c, 14, color: c.ink2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.dreamLeaveAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.dreamStayAction),
          ),
        ],
      ),
    );
  }
}

class DreamStateStrip extends StatelessWidget {
  const DreamStateStrip({super.key, required this.c, required this.state});

  final YxPalette c;
  final DreamState state;

  @override
  Widget build(BuildContext context) {
    String metric(String label, int? value) =>
        value == null ? label : '$label ${value.clamp(0, 100)}%';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.characterSoft,
        border: Border.all(color: c.character.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              YxTag(c: c, text: state.emotionLabel, variant: 'solid'),
              YxTag(
                c: c,
                text: metric(context.l10n.dreamStability, state.dreamStability),
              ),
              YxTag(
                c: c,
                text: metric(context.l10n.dreamDepth, state.dreamDepth),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DreamEntrance extends StatelessWidget {
  const DreamEntrance({
    super.key,
    required this.c,
    required this.name,
    required this.loading,
    required this.entering,
    required this.error,
    required this.stats,
    required this.onEnter,
    this.retry,
    this.preparation,
    this.canEnter = true,
    this.enterLabel,
  });

  final YxPalette c;
  final String name;
  final bool loading;
  final bool entering;
  final String? error;
  final DreamStats? stats;
  final VoidCallback onEnter;
  final VoidCallback? retry;
  final Widget? preparation;
  final bool canEnter;
  final String? enterLabel;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final buttonDisabled = loading || entering || (retry == null && !canEnter);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.nights_stay_outlined, size: 44, color: c.character),
            const SizedBox(height: 18),
            Text(
              loading ? l.dreamFindingEntrance : l.dreamHeaderTitle(name),
              textAlign: TextAlign.center,
              style: serif(
                c,
                25,
                weight: FontWeight.w500,
              ).copyWith(letterSpacing: 1.4),
            ),
            if (preparation != null && !loading) ...[
              const SizedBox(height: 20),
              preparation!,
            ],
            if (error != null) ...[
              const SizedBox(height: 16),
              Text(
                l.dreamNetworkRetry,
                textAlign: TextAlign.center,
                style: serif(c, 14, color: c.ink2),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.characterDeep,
                foregroundColor: c.characterOn,
                padding: const EdgeInsets.symmetric(
                  horizontal: 34,
                  vertical: 14,
                ),
              ),
              onPressed: buttonDisabled ? null : retry ?? onEnter,
              child: Text(
                entering
                    ? l.dreamEntering
                    : retry != null
                    ? l.retryAction
                    : enterLabel ?? l.dreamFreeEntry,
              ),
            ),
            if ((stats?.totalValid ?? 0) > 0) ...[
              const SizedBox(height: 18),
              Text(
                l.dreamValidCount(stats!.totalValid),
                style: serif(c, 13, color: c.ink2),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DreamSceneLine extends StatelessWidget {
  const DreamSceneLine({super.key, required this.c, required this.text});

  final YxPalette c;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Divider(color: c.surfaceEdge)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              text,
              style: mono(c, 10, color: c.ink3),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(child: Divider(color: c.surfaceEdge)),
        ],
      ),
    );
  }
}

/// 按 say/do/env/feel/narration 分段渲染一条梦境回复。
/// 视觉分层参考 Emerald-client 的 DreamChatPanel.tsx，不做像素级对齐。
class DreamSegmentedMessage extends StatelessWidget {
  const DreamSegmentedMessage({
    super.key,
    required this.c,
    required this.time,
    required this.prefs,
    required this.segments,
    this.profileDisplayName = kFallbackCharacterDisplayName,
    this.profileAvatarBytes,
    this.animate = false,
    this.onRevealStarted,
    this.onRevealSkipped,
  });

  final YxPalette c;
  final String time;
  final YxPrefs prefs;
  final List<NarrativeSegment> segments;
  final String profileDisplayName;
  final Uint8List? profileAvatarBytes;
  final bool animate;
  final VoidCallback? onRevealStarted;
  final VoidCallback? onRevealSkipped;

  @override
  Widget build(BuildContext context) {
    final layout = ConversationPresentation.dreamOf(context);
    final flow = isFlowDream(layout);
    final content = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final segment in segments)
            _buildSegment(segment, layout == DreamLayout.moonlit, flow),
        ],
      ),
    );
    return flow
        ? DreamFlowReply(
            c: c,
            layout: layout,
            speaker: profileDisplayName,
            child: content,
          )
        : content;
  }

  Widget _description({
    required Widget child,
    bool moonlit = false,
    bool flow = false,
  }) => Container(
    width: double.infinity,
    margin: EdgeInsets.symmetric(
      horizontal: moonlit || flow ? 0 : 22,
      vertical: moonlit ? 0 : 7,
    ),
    padding: EdgeInsets.fromLTRB(
      moonlit ? 0 : 14,
      moonlit ? 4 : 11,
      moonlit ? 0 : 14,
      moonlit ? 25 : 11,
    ),
    decoration: moonlit
        ? null
        : BoxDecoration(
            color: c.surfaceSoft.withValues(
              alpha: prefs.dreamDescriptionOpacity * (moonlit ? .45 : 1),
            ),
            border: Border.all(color: c.ink3.withValues(alpha: .3), width: .7),
            borderRadius: BorderRadius.circular(6),
          ),
    child: child,
  );

  Widget _buildSegment(NarrativeSegment segment, bool moonlit, bool flow) {
    switch (segment.type) {
      case 'say':
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!moonlit && !flow)
                YxAvatar(
                  c: c,
                  size: 28,
                  imageBytes: profileAvatarBytes,
                  text: profileDisplayName.characters.firstOrNull ?? "☾",
                ),
              if (!moonlit && !flow) const SizedBox(width: 8),
              Flexible(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 520),
                  padding: moonlit || flow
                      ? EdgeInsets.zero
                      : const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                  decoration: moonlit || flow
                      ? null
                      : BoxDecoration(
                          color: c.surfaceSoft,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(5),
                            topRight: Radius.circular(17),
                            bottomLeft: Radius.circular(17),
                            bottomRight: Radius.circular(17),
                          ),
                        ),
                  child: AnimatedRevealText(
                    text: segment.text,
                    animate: animate,
                    onRevealStarted: onRevealStarted,
                    onRevealSkipped: onRevealSkipped,
                    style:
                        (moonlit
                                ? referenceSerif(
                                    c,
                                    15 * prefs.dreamChatSize / 16,
                                    height: 1.95,
                                  ).copyWith(
                                    fontSize: 15 * prefs.dreamChatSize / 16,
                                  )
                                : contentSerif(c, prefs.dreamChatSize))
                            .copyWith(
                              color: prefs.dreamChatColor == null
                                  ? c.ink1
                                  : Color(prefs.dreamChatColor!),
                            ),
                  ),
                ),
              ),
            ],
          ),
        );
      case 'do':
      case 'feel':
        final weak = segment.type == 'feel';
        return _description(
          moonlit: moonlit,
          flow: flow,
          child: AnimatedRevealText(
            text: segment.text,
            animate: animate,
            onRevealStarted: onRevealStarted,
            onRevealSkipped: onRevealSkipped,
            style:
                (moonlit
                        ? referenceSerif(
                            c,
                            11 * prefs.dreamActionSize / 16,
                            height: 2.1,
                            spacing: 1,
                          ).copyWith(fontSize: 11 * prefs.dreamActionSize / 16)
                        : contentSerif(c, prefs.dreamActionSize))
                    .copyWith(
                      color: prefs.dreamActionColor == null
                          ? c.ink2
                          : Color(prefs.dreamActionColor!),
                    )
                    .copyWith(
                      fontStyle: FontStyle.normal,
                      letterSpacing: weak ? 0.4 : null,
                    ),
          ),
        );
      case 'env':
      case 'narration':
      default:
        return _description(
          moonlit: moonlit,
          flow: flow,
          child: AnimatedRevealText(
            text: segment.text,
            animate: animate,
            onRevealStarted: onRevealStarted,
            onRevealSkipped: onRevealSkipped,
            style:
                (moonlit
                        ? referenceSerif(
                            c,
                            11 * prefs.dreamNarrationSize / 16,
                            height: 2.1,
                            spacing: 1,
                          ).copyWith(
                            fontSize: 11 * prefs.dreamNarrationSize / 16,
                          )
                        : contentSerif(c, prefs.dreamNarrationSize))
                    .copyWith(
                      color: prefs.dreamNarrationColor == null
                          ? c.ink3
                          : Color(prefs.dreamNarrationColor!),
                    ),
          ),
        );
    }
  }
}

class DreamComposer extends StatefulWidget {
  const DreamComposer({
    super.key,
    required this.c,
    required this.sending,
    required this.enabled,
    required this.onSend,
    this.prefs = const YxPrefs(),
    this.suggestedText,
    this.candidate,
    this.suggestedRevision = 0,
  });

  final YxPalette c;
  final bool sending;
  final bool enabled;
  final ValueChanged<String> onSend;
  final YxPrefs prefs;
  final String? suggestedText;
  final String? candidate;
  final int suggestedRevision;

  @override
  State<DreamComposer> createState() => _DreamComposerState();
}

class _DreamComposerState extends State<DreamComposer> {
  final TextEditingController _controller = TextEditingController();

  @override
  void didUpdateWidget(covariant DreamComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.suggestedText;
    if (widget.suggestedRevision != oldWidget.suggestedRevision &&
        _controller.text.isEmpty &&
        next != null &&
        next.isNotEmpty) {
      _controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final value = _controller.text.trim();
    if (value.isEmpty || !widget.enabled || widget.sending) return;
    widget.onSend(value);
    _controller.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final flow = isFlowDream(ConversationPresentation.dreamOf(context));
    final moonlit =
        ConversationPresentation.dreamOf(context) == DreamLayout.moonlit;
    final composer = Container(
      color: flow
          ? Colors.transparent
          : moonlit
          ? c.surface.withValues(alpha: .35)
          : c.surfaceSoft.withValues(alpha: widget.prefs.chatBubbleOpacity),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 38, maxHeight: 92),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: flow
                    ? Colors.transparent
                    : moonlit
                    ? c.ink1.withValues(alpha: .06)
                    : c.surface.withValues(
                        alpha: widget.prefs.chatBubbleOpacity,
                      ),
                border: flow ? null : Border.all(color: c.surfaceEdge),
                borderRadius: BorderRadius.circular(flow || moonlit ? 24 : 4),
              ),
              child: TextField(
                controller: _controller,
                enabled: widget.enabled,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                style: moonlit
                    ? referenceUiText(
                        c,
                        12 * widget.prefs.dreamChatSize / 16,
                      ).copyWith(fontSize: 12 * widget.prefs.dreamChatSize / 16)
                    : contentSerif(c, widget.prefs.dreamChatSize),
                decoration: InputDecoration.collapsed(
                  hintText: moonlit
                      ? null
                      : widget.enabled
                      ? context.l10n.dreamComposerHint
                      : context.l10n.dreamWaitingBehindDoor,
                  hintStyle: serif(
                    c,
                    widget.prefs.dreamChatSize,
                    color: c.ink3,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 38,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.send,
                foregroundColor: c.surface,
                disabledBackgroundColor: c.send.withValues(alpha: .45),
                disabledForegroundColor: c.surface.withValues(alpha: .8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(flow ? 24 : 3),
                ),
              ),
              onPressed:
                  widget.enabled &&
                      !widget.sending &&
                      _controller.text.trim().isNotEmpty
                  ? _send
                  : null,
              icon: Icon(
                flow ? Icons.arrow_upward_rounded : Icons.send_rounded,
                size: 15,
              ),
              label: Text(
                context.l10n.sendAction,
                style: mono(c, 11, color: c.surface),
              ),
            ),
          ),
        ],
      ),
    );
    final candidate = widget.candidate;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.enabled &&
            !widget.sending &&
            _controller.text.isEmpty &&
            candidate != null &&
            candidate.isNotEmpty)
          TextButton(
            onPressed: () {
              if (_controller.text.isNotEmpty) return;
              _controller.value = TextEditingValue(
                text: candidate,
                selection: TextSelection.collapsed(offset: candidate.length),
              );
              setState(() {});
            },
            child: Text(
              candidate,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        composer,
      ],
    );
    return flow
        ? Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: DreamFlowGlass(radius: 28, child: content),
          )
        : content;
  }
}
