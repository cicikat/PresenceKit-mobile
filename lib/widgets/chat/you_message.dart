// Chat widget split from chat_widgets.dart (Phase 3). Class bodies are
// verbatim; _QuoteBar/_ChatDateDivider were renamed QuoteBar/ChatDateDivider
// because Dart privates cannot cross libraries.

import '../reference_typography.dart';
import '../../models/ui_layout.dart';
import '../conversation_presentation.dart';
import 'dart:math' as math;
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/dream_appearance.dart';
import '../dream_flow_chrome.dart';
import 'package:flutter/services.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../widgets/common_widgets.dart';
import '../chat_image.dart';
import '../../models/screen_context.dart';
import 'chat_media_widgets.dart';
import 'chat_message_actions.dart';
import 'wujian_flow.dart';

class YouMessage extends StatefulWidget {
  const YouMessage({
    super.key,
    required this.c,
    required this.time,
    required this.text,
    required this.prefs,
    this.quotedText,
    this.quotedAuthor,
    this.failed = false,
    this.uncertain = false,
    this.pending = false,
    this.deliveryLabel,
    this.onCancelSend,
    this.onRemoveOutgoing,
    this.unanswered = false,
    this.onDeliveryDetails,
    this.onRetry,
    this.onReply,
    this.onDeleteRound,
    this.showDateDivider = false,
    this.dateKey,
    this.attachments = const [],
    this.mediaRefs = const [],
    this.uploadNote = '',
    this.showHeader = true,
    this.loadCanonicalMedia,
  });

  final YxPalette c;
  final String time;
  final String text;
  final YxPrefs prefs;
  final String? quotedText;
  final String? quotedAuthor;
  final bool failed;
  final bool uncertain;
  final bool pending;
  final String? deliveryLabel;
  final VoidCallback? onCancelSend;
  final VoidCallback? onRemoveOutgoing;
  final bool unanswered;
  final VoidCallback? onDeliveryDetails;
  final VoidCallback? onRetry;
  final VoidCallback? onReply;
  final VoidCallback? onDeleteRound;
  final bool showDateDivider;
  final String? dateKey;
  final List<PickedUploadFile> attachments;
  final List<ChatMediaRef> mediaRefs;
  final String uploadNote;
  final bool showHeader;
  final Future<Uint8List?> Function(ChatMediaRef ref)? loadCanonicalMedia;

  @override
  State<YouMessage> createState() => _YouMessageState();
}

class _YouMessageState extends State<YouMessage> {
  Future<void> _handleLongPress(Offset globalPosition) async {
    final action = await showChatBubbleMenu(
      context: context,
      position: globalPosition,
      showReply: widget.onReply != null,
      showDeleteRound:
          widget.onDeleteRound != null || widget.onRemoveOutgoing != null,
      deleteLabel: widget.onRemoveOutgoing == null
          ? null
          : context.l10n.chatHideLocal,
      showCancelSend: widget.onCancelSend != null,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case ChatBubbleAction.copy:
        await Clipboard.setData(ClipboardData(text: widget.text));
        break;
      case ChatBubbleAction.selectAll:
        await showChatTextSelection(context, widget.text);
        break;
      case ChatBubbleAction.reply:
        widget.onReply?.call();
        break;
      case ChatBubbleAction.deleteRound:
        (widget.onRemoveOutgoing ?? widget.onDeleteRound)?.call();
        break;
      case ChatBubbleAction.cancelSend:
        widget.onCancelSend?.call();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final presentation = ConversationPresentation.of(context);
    final messenger = presentation?.daily == DailyLayout.messenger;
    final window =
        presentation?.daily == DailyLayout.reverie ||
        presentation?.daily == DailyLayout.noir;

    final c = widget.c;
    final flow = isFlowDream(presentation?.dream ?? DreamLayout.classic);
    final moonlit = presentation?.dream == DreamLayout.moonlit || flow;
    final letter =
        ConversationPresentation.dailyOf(context) == DailyLayout.letter;
    final text = widget.text;
    final prefs = widget.prefs;
    final messageStyle = letter
        ? referenceUiText(c, prefs.fontSize, height: 1.9, color: c.ink1)
        : window
        ? referenceUiText(
            c,
            12 * prefs.fontSize / 16,
            height: 1.9,
            color: c.userBubbleText,
          ).copyWith(fontSize: 12 * prefs.fontSize / 16)
        : moonlit
        ? referenceSerif(
            c,
            13 * prefs.fontSize / 16,
            height: 1.95,
            color: c.ink1,
          ).copyWith(fontSize: 13 * prefs.fontSize / 16)
        : messenger
        ? messengerContentText(
            context,
            c,
            prefs.fontSize,
            color: c.userBubbleText,
          )
        : contentSerif(c, prefs.fontSize, color: c.userBubbleText);
    final attachment = AttachmentPlaceholder.parse(text);
    final canonicalImages = widget.mediaRefs
        .where((ref) => ref.isImage)
        .toList(growable: false);
    final hasImages =
        widget.attachments.any((file) => file.isImage) ||
        attachment?.isImage == true ||
        (widget.attachments.isEmpty && canonicalImages.isNotEmpty);
    final content = Padding(
      padding: EdgeInsets.only(
        top: messenger
            ? messengerCssPixels(context, 10)
            : letter
            ? 0
            : window
            ? 14
            : 0,
        bottom: messenger
            ? messengerCssPixels(context, 10)
            : letter
            ? 24
            : window
            ? 18
            : 14,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: letter
            ? MainAxisAlignment.start
            : MainAxisAlignment.end,
        children: [
          if (widget.failed)
            IconButton(
              tooltip: widget.onRetry != null
                  ? context.l10n.chatSendFailedRetry
                  : context.l10n.chatDeliveryActions,
              onPressed: widget.onRetry ?? widget.onDeliveryDetails,
              icon: const Icon(Icons.error, color: Color(0xFFE53935)),
              iconSize: 22,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            )
          else if (widget.uncertain)
            IconButton(
              tooltip: context.l10n.chatDeliveryActions,
              onPressed: widget.onDeliveryDetails,
              icon: Icon(Icons.help_outline_rounded, color: c.ink3),
              iconSize: 18,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
          Flexible(
            child: Column(
              crossAxisAlignment: letter
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.end,
              children: [
                if (widget.showDateDivider && widget.dateKey != null)
                  ChatDateDivider(
                    c: c,
                    dateKey: widget.dateKey!,
                    role: context.l10n.chatRoleYou,
                  ),
                if (widget.showHeader && !letter && !window && !messenger)
                  Text(
                    messenger
                        ? widget.time
                        : widget.prefs.showChatTime
                        ? '${context.l10n.chatRoleYou}  ${widget.time}'
                        : context.l10n.chatRoleYou,
                    style: mono(c, 9.5, color: c.ink3),
                  ),
                if (widget.showHeader && !letter && !window && !messenger)
                  const SizedBox(height: 4),
                GestureDetector(
                  onTap: widget.pending ? widget.onDeliveryDetails : null,
                  onLongPressStart:
                      attachment == null ||
                          widget.onCancelSend != null ||
                          widget.onRemoveOutgoing != null ||
                          widget.onDeleteRound != null
                      ? (details) =>
                            unawaited(_handleLongPress(details.globalPosition))
                      : null,
                  child: Container(
                    margin: window
                        ? const EdgeInsets.only(left: 37)
                        : EdgeInsets.zero,
                    width: letter || window ? double.infinity : null,
                    constraints: BoxConstraints(
                      maxWidth: letter || window
                          ? double.infinity
                          : messenger
                          ? messengerBubbleMaxWidth(context)
                          : 280,
                    ),
                    padding: hasImages
                        ? EdgeInsets.zero
                        : messenger
                        ? EdgeInsets.all(messengerCssPixels(context, 10))
                        : letter
                        ? const EdgeInsets.only(left: 14)
                        : const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                    decoration: hasImages
                        ? null
                        : messenger
                        ? messengerBubble(
                            c.userBubble.withValues(
                              alpha: prefs.chatBubbleOpacity,
                            ),
                            outgoing: true,
                            cssScale: messengerCssPixels(context, 1),
                          )
                        : BoxDecoration(
                            // Wujian letter style: no bubble fill for the
                            // user's lines, just a 2px lotus-plum rule.
                            color: letter
                                ? Colors.transparent
                                : c.userBubble.withValues(
                                    alpha: flow
                                        ? 0
                                        : moonlit
                                        ? .32
                                        : prefs.chatBubbleOpacity,
                                  ),
                            border: window
                                ? Border.all(color: c.surfaceEdge)
                                : letter
                                ? Border(
                                    left: BorderSide(color: c.ink4, width: 2),
                                  )
                                : null,
                            borderRadius: window
                                ? const BorderRadius.only(
                                    topLeft: Radius.circular(13),
                                    topRight: Radius.circular(13),
                                    bottomLeft: Radius.circular(13),
                                    bottomRight: Radius.circular(2),
                                  )
                                : BorderRadius.circular(letter ? 0 : 6),
                          ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: letter
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      children: [
                        if (letter && widget.showHeader) ...[
                          WujianByLine(
                            c: c,
                            name: context.l10n.chatRoleYou,
                            time: prefs.showChatTime ? widget.time : null,
                            user: true,
                          ),
                          const SizedBox(height: 9),
                        ],
                        widget.attachments.isNotEmpty
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: letter
                                    ? CrossAxisAlignment.start
                                    : CrossAxisAlignment.end,
                                children: [
                                  for (final file in widget.attachments)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: file.isImage
                                          ? ChatImage(bytes: file.bytes)
                                          : UserAttachmentCard(
                                              c: c,
                                              attachment: AttachmentPlaceholder(
                                                filename: file.name,
                                                note: '',
                                                kind: 'file',
                                              ),
                                              fontSize: prefs.fontSize,
                                              textStyle: messageStyle,
                                            ),
                                    ),
                                  if (widget.uploadNote.isNotEmpty)
                                    hasImages
                                        ? _ImageCaptionBubble(
                                            c: c,
                                            text: widget.uploadNote,
                                            fontSize: prefs.fontSize,
                                            opacity: prefs.chatBubbleOpacity,
                                          )
                                        : Text(
                                            widget.uploadNote,
                                            style: messageStyle,
                                          ),
                                ],
                              )
                            : canonicalImages.isNotEmpty
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: letter
                                    ? CrossAxisAlignment.start
                                    : CrossAxisAlignment.end,
                                children: [
                                  for (final ref in canonicalImages)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: CanonicalChatImage(
                                        ref: ref,
                                        load: widget.loadCanonicalMedia,
                                      ),
                                    ),
                                ],
                              )
                            : attachment != null
                            ? UserAttachmentCard(
                                c: c,
                                attachment: attachment,
                                fontSize: prefs.fontSize,
                                bubbleOpacity: prefs.chatBubbleOpacity,
                                textStyle: messageStyle,
                              )
                            : Text(text, style: messageStyle),
                        if (window &&
                            widget.showHeader &&
                            prefs.showChatTime) ...[
                          const SizedBox(height: 4),
                          Text(
                            widget.time,
                            style: referenceUiText(c, 8, color: c.ink3),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (widget.unanswered)
                  Text(
                    context.l10n.chatUnanswered,
                    style: mono(c, 11, color: c.ink2),
                  ),
                if (widget.quotedText != null)
                  messenger
                      ? MessengerQuote(
                          c: c,
                          text: widget.quotedText!,
                          author: widget.quotedAuthor,
                        )
                      : QuoteBar(c: c, text: widget.quotedText!, dark: true),
              ],
            ),
          ),
          if ((!letter && !window && !moonlit && prefs.showYouAvatar) ||
              messenger) ...[
            SizedBox(width: messenger ? messengerCssPixels(context, 12) : 8),
            Padding(
              padding: EdgeInsets.only(
                top: messenger
                    ? 0
                    : widget.showHeader
                    ? 18
                    : 0,
              ),
              child: YxAvatar(
                c: c,
                text: messenger && presentation!.userName.isNotEmpty
                    ? presentation.userName.characters.first
                    : context.l10n.chatRoleYou.characters.first,
                imageBytes: messenger ? presentation?.userAvatar : null,
                size: messenger ? messengerCssPixels(context, 30) : 28,
                cornerRadius: messenger ? messengerCssPixels(context, 5) : null,
                transparentFrame: messenger,
              ),
            ),
          ],
        ],
      ),
    );
    return flow
        ? DreamFlowReply(
            c: c,
            layout: presentation!.dream,
            outgoing: true,
            child: content,
          )
        : content;
  }
}

class _ImageCaptionBubble extends StatelessWidget {
  const _ImageCaptionBubble({
    required this.c,
    required this.text,
    required this.fontSize,
    required this.opacity,
  });
  final YxPalette c;
  final String text;
  final double fontSize;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('image-caption-bubble'),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
    decoration: BoxDecoration(
      color: c.userBubble.withValues(alpha: opacity),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: contentSerif(c, fontSize, color: c.userBubbleText),
    ),
  );
}

class UserAttachmentCard extends StatelessWidget {
  const UserAttachmentCard({
    super.key,
    required this.c,
    required this.attachment,
    required this.fontSize,
    this.bubbleOpacity = .94,
    this.textStyle,
  });

  final YxPalette c;
  final AttachmentPlaceholder attachment;
  final double fontSize;
  final double bubbleOpacity;

  /// Style of the surrounding message text; the filename is set in it
  /// verbatim — no label line, no icon box, no bold.
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final imageBytes = attachment.isImage
        ? _decodeDataImage(attachment.filename)
        : null;
    if (imageBytes != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ChatImage(bytes: imageBytes),
          if (attachment.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _ImageCaptionBubble(
                c: c,
                text: attachment.note,
                fontSize: fontSize,
                opacity: bubbleOpacity,
              ),
            ),
        ],
      );
    }
    final style = textStyle ?? serif(c, fontSize, color: c.userBubbleText);
    // Files sit inside the shared file bar (pooled mark at the left);
    // the filename keeps the surrounding message text style verbatim —
    // no label line, no bold. Images above stay bare and never land here.
    return WujianFileBar(
      c: c,
      seed: attachment.filename,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            attachment.filename.startsWith('data:')
                ? context.l10n.imageDecodeFailed
                : attachment.filename,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
          if (attachment.note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              attachment.note,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                fontSize: math.max(12, fontSize - 1),
                color: style.color?.withValues(alpha: 0.72),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Uint8List? _decodeDataImage(String value) {
  final i = value.indexOf('base64,');
  if (i < 0) return null;
  try {
    return base64Decode(value.substring(i + 7));
  } catch (_) {
    return null;
  }
}
