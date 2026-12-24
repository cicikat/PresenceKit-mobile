// Chat widget split from chat_widgets.dart (Phase 3). Class bodies are
// verbatim; _QuoteBar/_ChatDateDivider were renamed QuoteBar/ChatDateDivider
// because Dart privates cannot cross libraries.

import '../../models/ui_layout.dart';
import '../conversation_presentation.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../widgets/common_widgets.dart';
import '../inline_display_text.dart';
import '../../models/inline_display.dart';

enum ChatBubbleAction { copy, selectAll, reply, cancelSend, deleteRound }

/// 长按气泡弹出的复制/全选/回复菜单；回复仅对角色气泡传 [showReply]=true。
Future<ChatBubbleAction?> showChatBubbleMenu({
  required BuildContext context,
  required Offset position,
  required bool showReply,
  bool showCancelSend = false,
  bool showDeleteRound = false,
  String? deleteLabel,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  return showMenu<ChatBubbleAction>(
    context: context,
    requestFocus: false,
    position: RelativeRect.fromRect(
      position & const Size(1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      if (showDeleteRound)
        PopupMenuItem(
          value: ChatBubbleAction.deleteRound,
          child: Text(deleteLabel ?? context.l10n.chatDeleteRound),
        ),
      if (showCancelSend)
        PopupMenuItem(
          value: ChatBubbleAction.cancelSend,
          child: Text(context.l10n.chatCancelSend),
        ),
      PopupMenuItem(
        value: ChatBubbleAction.copy,
        child: Text(context.l10n.copyAction),
      ),
      PopupMenuItem(
        value: ChatBubbleAction.selectAll,
        child: Text(context.l10n.selectAllAction),
      ),
      if (showReply)
        PopupMenuItem(
          value: ChatBubbleAction.reply,
          child: Text(context.l10n.replyAction),
        ),
    ],
  );
}

class _ChatSelectionController extends TextEditingController {
  _ChatSelectionController(String text, this.displayText, this.accent)
    : super(text: text);
  final String? displayText;
  final Color accent;
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) => inlineDisplaySpan(
    text: text,
    displayText: displayText,
    style: style ?? const TextStyle(),
    accent: accent,
  );
}

Future<void> showChatTextSelection(
  BuildContext context,
  String text, {
  String? displayText,
  Color accent = Colors.red,
}) async {
  final visible = validatedInlineDisplay(
    text,
    displayText,
  ).map((run) => run.text).join();
  final controller = _ChatSelectionController(
    visible,
    displayText ?? text,
    accent,
  )..selection = TextSelection(baseOffset: 0, extentOffset: visible.length);
  try {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            readOnly: true,
            autofocus: true,
            showCursor: false,
            minLines: 1,
            maxLines: 12,
            decoration: const InputDecoration(border: InputBorder.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final selection = controller.selection;
              await Clipboard.setData(
                ClipboardData(
                  text: selection.isValid ? selection.textInside(text) : text,
                ),
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(context.l10n.copyAction),
          ),
        ],
      ),
    );
  } finally {
    // The dialog reverse transition still owns the editable for one frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }
}

class ReplyPreviewBar extends StatelessWidget {
  const ReplyPreviewBar({
    super.key,
    required this.c,
    required this.text,
    required this.label,
    required this.onCancel,
  });

  final YxPalette c;
  final String text;
  final String label;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final daily = ConversationPresentation.dailyOf(context);
    final classic =
        daily == DailyLayout.classic &&
        ConversationPresentation.dreamOf(context) == DreamLayout.classic;
    final letter = daily == DailyLayout.letter;
    return Container(
      color: letter ? c.surface : c.surfaceSoft,
      padding: letter
          ? const EdgeInsets.fromLTRB(14, 8, 14, 0)
          : const EdgeInsets.fromLTRB(12, 8, 8, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: classic
              ? c.surface
              : letter
              ? c.surfaceSoft
              : null,
          border: classic
              ? Border(left: BorderSide(color: c.character, width: 3))
              : letter
              ? Border(left: BorderSide(color: c.character, width: 2.5))
              : Border(bottom: BorderSide(color: c.surfaceEdge)),
          borderRadius: letter
              ? const BorderRadius.only(
                  topRight: Radius.circular(9),
                  bottomRight: Radius.circular(9),
                )
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: mono(c, 9.5, color: c.character)),
                  Text.rich(
                    inlineDisplaySpan(
                      text: text,
                      style: mono(c, 11, color: c.ink3),
                      accent: c.character,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            YxIconButton(
              c: c,
              icon: Icons.close_rounded,
              size: 26,
              onPressed: onCancel,
              tooltip: context.l10n.cancelReplyTooltip,
            ),
          ],
        ),
      ),
    );
  }
}

class QuoteBar extends StatelessWidget {
  const QuoteBar({
    super.key,
    required this.c,
    required this.text,
    this.dark = false,
  });
  final YxPalette c;
  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final classic =
        ConversationPresentation.dailyOf(context) == DailyLayout.classic &&
        ConversationPresentation.dreamOf(context) == DreamLayout.classic;
    return Container(
      constraints: const BoxConstraints(maxWidth: 272),
      margin: const EdgeInsets.fromLTRB(6, 9, 6, 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: classic
          ? BoxDecoration(
              color: Colors.grey.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(4),
              border: Border(
                left: BorderSide(
                  color: dark ? c.characterOn : c.character,
                  width: 2,
                ),
              ),
            )
          : null,
      child: Text.rich(
        inlineDisplaySpan(
          text: text,
          style: mono(c, 10, color: c.ink2),
          accent: c.character,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
