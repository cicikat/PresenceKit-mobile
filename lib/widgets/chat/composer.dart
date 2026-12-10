// Chat widget split from chat_widgets.dart (Phase 3). Class bodies are
// verbatim; _QuoteBar/_ChatDateDivider were renamed QuoteBar/ChatDateDivider
// because Dart privates cannot cross libraries.

import '../reference_typography.dart';
import '../../models/ui_layout.dart';
import '../conversation_presentation.dart';
import 'wujian_flow.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../controllers/voice_input_controller.dart';
import '../../controllers/chat_draft_controller.dart';
import 'draft_composer_state.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../widgets/common_widgets.dart';

class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.c,
    required this.bubbleOpacity,
    required this.fontSize,
    required this.sending,
    required this.onOpenAttach,
    required this.onSend,
    required this.onVoiceRecordStart,
    required this.onVoiceRecordStop,
    required this.onVoiceRecordCancel,
    this.replyPreview,
    this.generating = false,
    this.onStopGeneration,
    this.characterName = '',
    this.draft,
  });

  final Widget? replyPreview;

  /// While the companion is generating, the send button morphs into a
  /// stop button (Phase 1.2) wired to [onStopGeneration].
  final bool generating;
  final VoidCallback? onStopGeneration;

  /// Character display name for the named composer placeholder
  /// ("Say something to {name}…"); comes from session/profile data.
  final String characterName;
  final ChatDraft? draft;
  final YxPalette c;
  final double bubbleOpacity;
  final double fontSize;
  final bool sending;
  final VoidCallback onOpenAttach;
  final Future<bool> Function(String) onSend;

  /// 开始录音；返回 false 表示启动失败（如无权限），composer 会回退到未录音态。
  final Future<String?> Function() onVoiceRecordStart;

  /// 停止录音并转写；返回识别文本（可能为空串），null 表示失败。
  final Future<VoiceInputResult> Function() onVoiceRecordStop;

  /// 中途放弃（如长按被系统手势打断），丢弃已录内容。
  final VoidCallback onVoiceRecordCancel;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends DraftComposerState<Composer> {
  @override
  ChatDraft? get providedDraft => widget.draft;
  bool _recording = false;
  bool _transcribing = false;
  String? _voiceError;

  Future<void> _handleRecordStart() async {
    if (_recording || _transcribing) return;
    setState(() => _recording = true);
    final error = await widget.onVoiceRecordStart();
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _recording = false;
        _voiceError = error;
      });
    }
  }

  Future<void> _handleRecordEnd() async {
    if (!_recording) return;
    setState(() {
      _recording = false;
      _transcribing = true;
    });
    final result = await widget.onVoiceRecordStop();
    if (!mounted) return;
    setState(() {
      _transcribing = false;
      _voiceError = result.error;
    });
    final text = result.text;
    if (result.isSuccess && text != null && text.trim().isNotEmpty) {
      final trimmed = text.trim();
      editor.text = editor.text.isEmpty
          ? trimmed
          : '${editor.text}$trimmed';
      editor.selection = TextSelection.collapsed(
        offset: editor.text.length,
      );
      draftText.value = editor.text;
    }
  }

  void _handleRecordCancel() {
    if (!_recording) return;
    setState(() {
      _recording = false;
      _voiceError = null;
    });
    widget.onVoiceRecordCancel();
  }

  @override
  void dispose() {
    if (_recording) widget.onVoiceRecordCancel();
    super.dispose();
  }

  Future<void> _submitDraft() => submitDraft(widget.onSend);

  Widget _messengerComposer(BuildContext context) {
    final c = widget.c;
    final l = context.l10n;
    Widget record(IconData icon, double size) => Tooltip(
      message: _recording ? l.releaseToSendTooltip : l.holdToTalkTooltip,
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _recording
              ? unawaited(_handleRecordEnd())
              : unawaited(_handleRecordStart()),
          onLongPressStart: (_) => unawaited(_handleRecordStart()),
          onLongPressEnd: (_) => unawaited(_handleRecordEnd()),
          onLongPressCancel: _handleRecordCancel,
          child: SizedBox(
            width: 36,
            height: 42,
            child: Center(
              child: icon == Icons.surround_sound_outlined
                  ? Container(
                      width: 29,
                      height: 29,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _recording ? c.send : c.ink1,
                          width: 1.6,
                        ),
                      ),
                      child: Icon(
                        Icons.volume_up_outlined,
                        size: 21,
                        color: _recording ? c.send : c.ink1,
                      ),
                    )
                  : Icon(icon, size: size, color: _recording ? c.send : c.ink1),
            ),
          ),
        ),
      ),
    );
    return ColoredBox(
      color: c.surfaceDeep,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  record(Icons.surround_sound_outlined, 30),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      key: const ValueKey('messenger-input-surface'),
                      constraints: const BoxConstraints(
                        minHeight: 48,
                        maxHeight: 112,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceSoft,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              child: TextField(
                                controller: editor,
                                minLines: 1,
                                maxLines: 3,
                                style: messengerContentText(
                                  context,
                                  c,
                                  widget.fontSize,
                                ),
                                decoration: const InputDecoration.collapsed(
                                  hintText: '',
                                ),
                                onChanged: (value) => draftText.value = value,
                              ),
                            ),
                          ),
                          if (_transcribing)
                            const SizedBox(
                              width: 30,
                              height: 20,
                              child: Center(
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            )
                          else
                            record(Icons.mic_none_rounded, 23),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: l.composerEmojiTooltip,
                    onSelected: (emoji) {
                      final selection = editor.selection;
                      final start = selection.isValid
                          ? selection.start
                          : editor.text.length;
                      final end = selection.isValid ? selection.end : start;
                      editor.value = TextEditingValue(
                        text: editor.text.replaceRange(start, end, emoji),
                        selection: TextSelection.collapsed(
                          offset: start + emoji.length,
                        ),
                      );
                      draftText.value = editor.text;
                    },
                    itemBuilder: (_) => ['😊', '😄', '🥰', '😂', '🥺', '❤️']
                        .map(
                          (emoji) =>
                              PopupMenuItem(value: emoji, child: Text(emoji)),
                        )
                        .toList(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Icon(
                        Icons.sentiment_satisfied_alt_outlined,
                        size: 31,
                        color: c.ink1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  ValueListenableBuilder<String>(
                    valueListenable: draftText,
                    builder: (context, draft, _) => draft.trim().isEmpty
                        ? IconButton(
                            tooltip: l.attachmentTooltip,
                            onPressed: widget.onOpenAttach,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 42,
                            ),
                            icon: Icon(
                              Icons.add_circle_outline,
                              size: 32,
                              color: c.ink1,
                            ),
                          )
                        : IconButton.filled(
                            tooltip: l.sendAction,
                            style: IconButton.styleFrom(
                              backgroundColor: c.send,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              unawaited(_submitDraft());
                            },
                            icon: const Icon(Icons.send_rounded, size: 20),
                          ),
                  ),
                ],
              ),
              if (widget.replyPreview != null)
                Padding(
                  padding: const EdgeInsets.only(left: 44, right: 98),
                  child: widget.replyPreview!,
                ),
              if (_voiceError != null)
                Text(
                  _voiceError!,
                  style: messengerText(c, 12, color: c.danger),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Wujian (letter) capsule row, prototype order: attach +, hold-to-talk
  /// mic, text field, and an always-present round send button on the
  /// right (pale while the draft is empty; morphs into the stop button
  /// while generating, reusing the existing stop wiring).
  Widget _wujianCapsuleRow(
    BuildContext context, {
    required TextStyle inputStyle,
    required String? placeholder,
  }) {
    final c = widget.c;
    final l10n = context.l10n;
    return Row(
      // Work order H: centre alignment puts the text slot, the 36px icon
      // slots and the 40px send disc on one shared centre line; the old
      // bottom alignment left each element centred on a different line.
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        YxIconButton(
          c: c,
          icon: Icons.add_rounded,
          borderless: true,
          size: 36,
          onPressed: widget.onOpenAttach,
          tooltip: l10n.attachmentTooltip,
        ),
        Tooltip(
          message: _recording
              ? l10n.releaseToSendTooltip
              : l10n.holdToTalkTooltip,
          child: GestureDetector(
            onLongPressStart: (_) => unawaited(_handleRecordStart()),
            onLongPressEnd: (_) => unawaited(_handleRecordEnd()),
            onLongPressCancel: _handleRecordCancel,
            child: YxIconButton(
              c: c,
              borderless: true,
              icon: _recording ? Icons.mic_rounded : Icons.mic_none_rounded,
              size: 36,
              onPressed: () {},
              onDark: _recording,
            ),
          ),
        ),
        Expanded(
          child: Container(
            // Work order H: the field lives in a 40px slot — the send
            // disc's height — with the text centred inside it, instead of
            // the old asymmetric fix of padding a shorter field upward.
            constraints: const BoxConstraints(minHeight: 40),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: TextField(
              controller: editor,
              minLines: 1,
              maxLines: 3,
              style: inputStyle,
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration.collapsed(
                hintText: placeholder,
                hintStyle: referenceUiText(c, widget.fontSize, color: c.ink3),
              ),
              onChanged: (value) => draftText.value = value,
            ),
          ),
        ),
        if (_transcribing)
          const SizedBox(
            width: 30,
            height: 36,
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        ValueListenableBuilder<String>(
          valueListenable: draftText,
          builder: (context, draft, _) {
            final generating =
                widget.generating && widget.onStopGeneration != null;
            final hasText = draft.trim().isNotEmpty;
            final enabled = generating || hasText;
            return Tooltip(
              message: l10n.sendAction,
              child: GestureDetector(
                onTap: !enabled
                    ? null
                    : generating
                    ? widget.onStopGeneration
                    : () => unawaited(_submitDraft()),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: enabled ? c.send : c.send.withValues(alpha: 0.30),
                  ),
                  child: Icon(
                    generating
                        ? Icons.stop_rounded
                        : Icons.arrow_upward_rounded,
                    size: 19,
                    color: c.characterOn,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final layout = ConversationPresentation.dailyOf(context);
    if (layout == DailyLayout.messenger) return _messengerComposer(context);
    final window = layout == DailyLayout.reverie || layout == DailyLayout.noir;
    final letter = layout == DailyLayout.letter;
    final reference = window || letter;
    final inputStyle = reference
        ? referenceUiText(
            widget.c,
            (window ? 11 : 12) * widget.fontSize / 16,
          ).copyWith(fontSize: (window ? 11 : 12) * widget.fontSize / 16)
        : contentSerif(widget.c, widget.fontSize);
    final placeholder = letter
        ? (widget.characterName.trim().isNotEmpty
              ? l10n.composerPlaceholderNamed(widget.characterName.trim())
              : l10n.composerPlaceholder)
        : layout == DailyLayout.classic
        ? l10n.composerPlaceholder
        : null;
    final entryRow = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        YxIconButton(
          c: widget.c,
          icon: Icons.add_rounded,
          borderless: reference,
          size: 38,
          onPressed: widget.onOpenAttach,
          tooltip: l10n.attachmentTooltip,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 38, maxHeight: 92),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: reference
                  ? Colors.transparent
                  : widget.c.surface.withValues(alpha: widget.bubbleOpacity),
              border: reference
                  ? null
                  : Border.all(color: widget.c.surfaceEdge),
              borderRadius: BorderRadius.circular(4),
            ),
            child: TextField(
              controller: editor,
              minLines: 1,
              maxLines: 3,
              style: inputStyle,
              decoration: InputDecoration.collapsed(
                hintText: placeholder,
                hintStyle: letter
                    ? referenceUiText(
                        widget.c,
                        widget.fontSize,
                        color: widget.c.ink3,
                      )
                    : serif(widget.c, widget.fontSize, color: widget.c.ink3),
              ),
              onChanged: (value) => draftText.value = value,
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder<String>(
          valueListenable: draftText,
          builder: (context, draft, _) {
            if (draft.trim().isEmpty) {
              if (_transcribing) {
                return SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: widget.c.ink3,
                      ),
                    ),
                  ),
                );
              }
              return Tooltip(
                message: _recording
                    ? l10n.releaseToSendTooltip
                    : l10n.holdToTalkTooltip,
                child: GestureDetector(
                  onLongPressStart: (_) => unawaited(_handleRecordStart()),
                  onLongPressEnd: (_) => unawaited(_handleRecordEnd()),
                  onLongPressCancel: _handleRecordCancel,
                  child: YxIconButton(
                    c: widget.c,
                    borderless: reference,
                    icon: _recording
                        ? Icons.mic_rounded
                        : Icons.mic_none_rounded,
                    size: 38,
                    onPressed: () {},
                    onDark: _recording,
                  ),
                ),
              );
            }
            if (reference) {
              return SizedBox(
                width: window ? 35 : 36,
                height: window ? 35 : 36,
                child: IconButton.filled(
                  tooltip: l10n.sendAction,
                  style: IconButton.styleFrom(
                    backgroundColor: widget.c.send,
                    foregroundColor: widget.c.surface,
                    shape: window
                        ? RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          )
                        : const CircleBorder(),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    if (widget.generating && widget.onStopGeneration != null) {
                      widget.onStopGeneration!();
                      return;
                    }
                    unawaited(_submitDraft());
                  },
                  icon: Icon(
                    widget.generating && widget.onStopGeneration != null
                        ? Icons.stop_rounded
                        : Icons.send_rounded,
                    size: 19,
                  ),
                ),
              );
            }
            return SizedBox(
              height: 38,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.c.send,
                  foregroundColor: widget.c.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                onPressed: () {
                  unawaited(_submitDraft());
                },
                icon: Icon(Icons.send_rounded, size: 15),
                label: Text(
                  l10n.sendAction,
                  style: mono(widget.c, 11, color: widget.c.surface),
                ),
              ),
            );
          },
        ),
      ],
    );

    return Container(
      margin: window
          ? const EdgeInsets.fromLTRB(14, 0, 14, 7)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: letter
            ? widget.c.surface
            : widget.c.surfaceSoft.withValues(alpha: widget.bubbleOpacity),
        border: window
            ? Border.all(color: widget.c.surfaceEdge)
            : reference
            ? Border(top: BorderSide(color: widget.c.surfaceEdge))
            : null,
        borderRadius: window ? BorderRadius.circular(8) : null,
      ),
      padding: window
          ? const EdgeInsets.fromLTRB(6, 8, 6, 6)
          : letter
          ? const EdgeInsets.fromLTRB(14, 10, 14, 13)
          : reference
          ? const EdgeInsets.fromLTRB(17, 9, 17, 9)
          : const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (window)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 3),
              child: Text(
                l10n.referenceChatTab,
                style: referenceUiText(
                  widget.c,
                  7,
                  color: widget.c.ink3,
                  spacing: 1,
                ),
              ),
            ),
          if (letter)
            Container(
              constraints: const BoxConstraints(minHeight: 56),
              // Work order H: centre the row when the 56px minimum leaves
              // slack; without this the row hugged the top padding and the
              // whole capsule content sat high.
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: wujianCardColor(widget.c),
                border: Border.all(color: widget.c.ink4),
                borderRadius: BorderRadius.circular(28),
              ),
              child: _wujianCapsuleRow(
                context,
                inputStyle: inputStyle,
                placeholder: placeholder,
              ),
            )
          else
            entryRow,
          if (_voiceError != null) ...[
            const SizedBox(height: 6),
            Text(
              _voiceError!,
              style: mono(widget.c, 9.5, color: widget.c.danger),
            ),
            const SizedBox(height: 4),
          ],
          ValueListenableBuilder<String>(
            valueListenable: draftText,
            builder: (context, draft, _) =>
                draft.isEmpty || layout == DailyLayout.messenger || reference
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        l10n.characterCount(draft.length),
                        style: mono(widget.c, 9.5, color: widget.c.ink3),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
