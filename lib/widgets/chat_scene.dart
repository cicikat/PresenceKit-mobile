import '../models/messenger_display.dart';
import 'reference_layout_shell.dart';
import 'reverie_scene.dart';
import '../models/ui_layout.dart';
import 'conversation_presentation.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/chat_controller.dart';
import '../services/mobile_outbox_store.dart';
import '../controllers/voice_input_controller.dart';
import '../models/app_models.dart';
import '../models/tool_activity.dart';
import '../l10n/l10n.dart';
import 'chat_widgets.dart';
import 'anchored_chat_list.dart';
import 'common_widgets.dart';
import 'edge_refresh.dart';
import 'reasoning_widgets.dart';
import 'tool_activity_widgets.dart';
import 'chat_artifact_widgets.dart';
import 'chat_task_card.dart';
import 'bubble_moods.dart';

class ChatScene extends StatelessWidget {
  const ChatScene({
    super.key,
    required this.c,
    this.layout = DailyLayout.classic,
    this.onRoute,
    this.userName = '',
    this.userAvatar,
    this.externalHeader = false,
    required this.dark,
    required this.prefs,
    required this.profileDisplayName,
    required this.profileAvatarBytes,
    required this.controller,
    required this.onOpenDrawer,
    required this.onOpenSettings,
    required this.onOpenAttach,
    required this.onToggleTheme,
    required this.onLockNow,
    required this.onOpenOrderAccessibility,
    required this.onOpenMeituan,
    required this.onOpenTaobao,
    required this.onShowOrderBubble,
    required this.onVoiceRecordStart,
    required this.onVoiceRecordStop,
    required this.onVoiceRecordCancel,
  });

  final bool externalHeader;
  final String userName;
  final Uint8List? userAvatar;
  final DailyLayout layout;
  final ValueChanged<AppRoute>? onRoute;
  final YxPalette c;
  final bool dark;
  final YxPrefs prefs;
  final String profileDisplayName;
  final Uint8List? profileAvatarBytes;
  final ChatController controller;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAttach;
  final VoidCallback onToggleTheme;
  final VoidCallback onLockNow;
  final VoidCallback onOpenOrderAccessibility;
  final VoidCallback onOpenMeituan;
  final VoidCallback onOpenTaobao;
  final VoidCallback onShowOrderBubble;
  final Future<String?> Function() onVoiceRecordStart;
  final Future<VoiceInputResult> Function() onVoiceRecordStop;
  final VoidCallback onVoiceRecordCancel;

  @override
  Widget build(BuildContext context) {
    return ConversationPresentation(
      daily: layout,
      userName: userName,
      userAvatar: userAvatar,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => MoodTimeline(
          controller: controller, revision: controller.moodRevision,
          turns: controller.timeline.map((m)=>m.turnId).whereType<String>().toSet().toList(),
          builder: (context, moods) => _build(context, moods),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, MoodTimelineState moods) {
    final l10n = context.l10n;
    Future<void> controlAction(Future<void> Function() action) async {
      try {
        await action();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.chatControlFailed)));
        }
      }
    }

    Future<void> deleteRound(ChatMessage message) async {
      final local = message.turnId == null;
      final queued = controller.deliveryState(message) != null;
      final title = local ? l10n.chatHideLocal : l10n.chatDeleteRound;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(
            local
                ? (queued ? l10n.chatOutboxLocalOnly : l10n.chatHideLocalHint)
                : l10n.chatDeleteRoundHint,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.chatControlCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(title),
            ),
          ],
        ),
      );
      if (confirmed == true && context.mounted) {
        await controlAction(
          () => !local
              ? controller.deleteRound(message)
              : queued
              ? controller.removeFromOutbox(message)
              : controller.hideUnanswered(message),
        );
      }
    }

    String? deliveryLabel(ChatMessage message) =>
        switch (controller.deliveryState(message)) {
          OutboxState.expired => l10n.chatQueueExpired,
          OutboxState.cancelled => l10n.chatSendCancelled,
          OutboxState.queued => l10n.chatOutboxQueued,
          OutboxState.sending =>
            message.uncertain ? l10n.chatReplyDelayed : l10n.chatOutboxSending,
          OutboxState.outcomeUnknown => l10n.chatReplyDelayed,
          OutboxState.blocked => l10n.chatOutboxBlocked,
          OutboxState.retryableFailed => l10n.chatSendFailed,
          OutboxState.skipped => l10n.chatOutboxSkipped,
          null => null,
        };
    void outgoingDetails() => showChatDeliveryDetails(context, controller);
    final connected = controller.mobileActive && controller.mobileError == null;

    final backendBusy = controller.sending;
    final himTyping = controller.himTyping;
    final loadingMoreHistory = controller.loadingMoreHistory;
    final historyLoaded = controller.historyLoaded;
    final timeline = controller.timeline;
    final visibleMessageLimit = controller.visibleMessageLimit;
    final scrollController = controller.scrollController;
    final showJumpToLatest = controller.showJumpToLatest;
    final unreadHimCount = controller.unreadHimCount;
    final presence = PresenceSnapshot.current(l10n);
    final totalMessageCount = timeline.length;
    ChatMessage? messageAt(int index) {
      if (index < 0 || index >= totalMessageCount) return null;
      return timeline[index];
    }

    final hiddenMessageCount = math.max(
      0,
      totalMessageCount - visibleMessageLimit,
    );
    final visibleMessageCount = totalMessageCount - hiddenMessageCount;
    final now = DateTime.now();
    final todayLine = l10n.chatTodayLine(
      MaterialLocalizations.of(context).formatFullDate(now),
      TimeOfDay.fromDateTime(now).format(context),
    );
    final classic = layout == DailyLayout.classic;
    final messenger = layout == DailyLayout.messenger;
    final window = layout == DailyLayout.reverie || layout == DailyLayout.noir;
    final letter = layout == DailyLayout.letter;
    final metaItems = <Widget>[
      if (letter) WujianDateStamp(c: c),
      if (window && onRoute != null)
        ReveriePortal(c: c, onOpen: () => onRoute!(AppRoute.dream)),
      if (loadingMoreHistory) MetaLine(c: c, text: l10n.chatLoadingOlder),
      if (hiddenMessageCount > 0)
        MetaLine(c: c, text: l10n.chatHiddenOlder(hiddenMessageCount)),
      if (classic) MetaLine(c: c, text: todayLine),
      if (letter && historyLoaded && totalMessageCount == 0 && !himTyping)
        WujianChatEmptyState(c: c),
      if (!letter && historyLoaded && timeline.isEmpty)
        MetaLine(c: c, text: l10n.chatEmptyHistory),
      SizedBox(height: hasReferenceShell(layout) ? 0 : 14),
    ];
    final rowIds = <Object>[
      for (var i = 0; i < metaItems.length; i++) 'meta-$i',
      for (final message in timeline.skip(hiddenMessageCount))
        message.task == null ? message.id : 'task-${message.task!.id}',
      if (himTyping) 'typing',
    ];
    return Stack(
      children: [
        Column(
          children: [
            if (hasReferenceShell(layout) && !externalHeader)
              ReferenceHeader(
                c: c,
                layout: layout,
                route: AppRoute.chat,
                name: profileDisplayName,
                onRoute: onRoute ?? (_) {},
                onMenu: onOpenDrawer,
                onSettings: onOpenSettings,
                onToggleTheme: onToggleTheme,
                dark: dark,
                connected: connected,
                avatarBytes: profileAvatarBytes,
                onDetails: outgoingDetails,
              )
            else if (!classic && !hasReferenceShell(layout))
              ConversationHeader(
                c: c,
                name: profileDisplayName,
                layout: layout,
                onMenu: onOpenDrawer,
                onSettings: onOpenSettings,
                onToggleTheme: onToggleTheme,
                dark: dark,
                onRoute: onRoute,
                connected: connected,
                avatarBytes: profileAvatarBytes,
                onDetails: outgoingDetails,
              )
            else if (classic)
              ChatTopBar(
                c: dark
                    ? c.copyWith(
                        characterDeep: const Color(0xFF090A09),
                        characterOn: const Color(0xFFF0E9DD),
                      )
                    : c,
                dark: dark,
                presence: presence,
                prefs: prefs,
                profileDisplayName: profileDisplayName,
                profileAvatarBytes: profileAvatarBytes,
                onToggleTheme: onToggleTheme,
                onOpenDrawer: onOpenDrawer,
                onOpenSettings: onOpenSettings,
                connected: connected,
                onDetails: outgoingDetails,
              ),
            ChatConnectionBanner(
              c: c,
              controller: controller,
              onDetails: outgoingDetails,
            ),
            Expanded(
              key: const ValueKey('daily-timeline'),
              child: EdgeRefresh(
                c: c,
                onRefresh: () async {
                  await controller.refreshConnection();
                  if (!context.mounted) return;
                  final error =
                      controller.mobileError ?? controller.historyError;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        error != null
                            ? l10n.chatRefreshUnavailable
                            : controller.syncFailed
                            ? l10n.chatSyncFailed
                            : controller.mobileActive
                            ? l10n.chatRefreshComplete
                            : l10n.chatRefreshUnavailable,
                      ),
                    ),
                  );
                },
                child: AnchoredChatList(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  controller: scrollController,
                  cacheExtent: 720,
                  padding: EdgeInsets.fromLTRB(
                    messenger
                        ? messengerCssPixels(context, 12)
                        : classic
                        ? 12
                        : window
                        ? 22
                        : letter
                        ? 18
                        : 25,
                    hasReferenceShell(layout) ? 0 : 14,
                    messenger
                        ? messengerCssPixels(context, 12)
                        : classic
                        ? 12
                        : window
                        ? 22
                        : letter
                        ? 18
                        : 25,
                    messenger
                        ? 14
                        : letter
                        ? 24
                        : 92,
                  ),
                  rowIds: rowIds,
                  itemBuilder: (context, index) {
                    if (index < metaItems.length) return metaItems[index];
                    final messageIndex = index - metaItems.length;
                    if (messageIndex >= visibleMessageCount) {
                      return TypingHimMessage(
                        c: c,
                        time: l10n.chatTyping,
                        prefs: prefs,
                        profileDisplayName: profileDisplayName,
                        profileAvatarBytes: profileAvatarBytes,
                      );
                    }
                    final globalMessageIndex =
                        hiddenMessageCount + messageIndex;
                    final m = timeline[globalMessageIndex];
                    final previous = messageAt(globalMessageIndex - 1);
                    if (m.task case final task?) {
                      return ChatTaskCard(
                        key: ValueKey('task-${task.id}'),
                        c: c,
                        task: task,
                        unavailable: m.taskUnavailable,
                        refresh: controller.refreshTasks,
                      );
                    }
                    final showDateDivider =
                        m.dateKey != null && m.dateKey != previous?.dateKey;
                    if (m.role == 'tool') {
                      if ((!classic && !letter) ||
                          !prefs.showToolActivity ||
                          m.toolActivity == null) {
                        return const SizedBox.shrink();
                      }
                      if (letter) {
                        // One turn/chain of tool activities renders as a
                        // single quiet bar at the group's first visible
                        // member; the other members render nothing. The
                        // turn ordering already keeps a turn's tool rows
                        // adjacent and seq-ordered.
                        final activity = m.toolActivity!;
                        var groupStart = globalMessageIndex;
                        for (var i = globalMessageIndex - 1; i >= 0; i--) {
                          final prev = messageAt(i);
                          if (prev == null ||
                              prev.role != 'tool' ||
                              !activity.sameGroup(prev.toolActivity)) {
                            break;
                          }
                          groupStart = i;
                        }
                        if (globalMessageIndex !=
                            math.max(groupStart, hiddenMessageCount)) {
                          return const SizedBox.shrink();
                        }
                        final group = <ToolActivity>[];
                        for (var i = groupStart; i < totalMessageCount; i++) {
                          final member = messageAt(i);
                          if (member == null ||
                              member.role != 'tool' ||
                              !activity.sameGroup(member.toolActivity)) {
                            break;
                          }
                          group.add(member.toolActivity!);
                        }
                        return WujianActivityBar(
                          key: ValueKey('tool-group-${group.first.eventId}'),
                          c: c,
                          activities: group,
                        );
                      }
                      final next = messageAt(globalMessageIndex + 1);
                      return ToolActivityRow(
                        key: ValueKey('tool-${m.toolActivity!.eventId}'),
                        c: c,
                        activity: m.toolActivity!,
                        connectBefore: m.toolActivity!.sameChain(
                          previous?.toolActivity,
                        ),
                        connectAfter: m.toolActivity!.sameChain(
                          next?.toolActivity,
                        ),
                      );
                    }
                    if (m.role == 'narration') {
                      return classic && prefs.showToolActivity
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 30,
                                vertical: 3,
                              ),
                              child: Text(
                                m.text,
                                textAlign: TextAlign.center,
                                style: mono(c, 9.5, color: c.ink2),
                              ),
                            )
                          : const SizedBox.shrink();
                    }
                    if (m.role == 'reasoning') {
                      if (!prefs.showReasoning) return const SizedBox.shrink();
                      return ReasoningPanel(
                        key: ValueKey('reasoning-${m.id}'),
                        c: c,
                        turnId: m.text,
                        unavailable: m.failed,
                        name: profileDisplayName,
                        initiallyExpanded: prefs.expandReasoning,
                        opacity: prefs.reasoningOpacity,
                        load: controller.loadReasoning,
                      );
                    }
                    if (m.role == 'him' &&
                        m.artifacts.isNotEmpty &&
                        m.text.isEmpty &&
                        m.sticker == null) {
                      return GestureDetector(
                        onLongPress: m.turnId == null
                            ? null
                            : () => deleteRound(m),
                        child: ArtifactMessage(
                          key: ValueKey('chat-${m.id}'),
                          c: c,
                          artifacts: m.artifacts,
                          fetch: controller.fetchArtifactBytes,
                          scopeChanges: controller,
                          previewScope: () => controller.artifactPreviewScope,
                          bubbleOpacity: prefs.chatBubbleOpacity,
                          senderName: profileDisplayName,
                          senderAvatarBytes: profileAvatarBytes,
                          senderTime: prefs.showChatTime ? m.time : null,
                        ),
                      );
                    }
                    final preceding = timeline
                        .take(globalMessageIndex)
                        .where((row) => row.role == 'you' || row.role == 'him');
                    final previousMessage = preceding.lastOrNull;
                    final quoteRole = messenger
                        ? messengerQuoteRole(m, preceding)
                        : null;
                    final quoteAuthor = quoteRole == 'him'
                        ? profileDisplayName
                        : quoteRole == 'you'
                        ? (userName.isNotEmpty ? userName : l10n.chatRoleYou)
                        : null;
                    final stamp = messengerMessageTime(m);
                    final stampClock =
                        '${stamp.hour.toString().padLeft(2, '0')}:${stamp.minute.toString().padLeft(2, '0')}';
                    final showMessengerTime =
                        messenger &&
                        prefs.showChatTime &&
                        (m.role == 'you' || m.role == 'him') &&
                        messengerShowsTimestamp(m, previousMessage);
                    return RepaintBoundary(
                      key: ValueKey('chat-${m.id}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showMessengerTime)
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: messengerCssPixels(context, 15),
                              ),
                              child: Text(
                                l10n.messengerTimestamp(
                                  stamp.month,
                                  stamp.day,
                                  stampClock,
                                ),
                                textAlign: TextAlign.center,
                                style: messengerText(
                                  c,
                                  messengerTimeFontSize,
                                  color: c.ink3,
                                ),
                              ),
                            ),
                          moods.wrap(m, timeline, m.role == 'you'
                              ? YouMessage(
                                  c: c,
                                  time: m.time,
                                  prefs: prefs,
                                  text: m.text,
                                  attachments: m.attachments,
                                  mediaRefs: m.mediaRefs,
                                  loadCanonicalMedia:
                                      controller.loadCanonicalMedia,
                                  uploadNote: m.uploadNote,
                                  quotedText: m.quotedText,
                                  quotedAuthor: quoteAuthor,
                                  failed: m.failed,
                                  uncertain: m.uncertain,
                                  pending:
                                      controller.deliveryState(m) ==
                                          OutboxState.queued ||
                                      controller.deliveryState(m) ==
                                          OutboxState.sending,
                                  deliveryLabel: deliveryLabel(m),
                                  onDeliveryDetails:
                                      deliveryLabel(m) != null ||
                                          m.failed ||
                                          m.uncertain
                                      ? outgoingDetails
                                      : null,
                                  onRetry: controller.canRetryMessage(m)
                                      ? () => controller.retryMessage(m)
                                      : m.uncertain
                                      ? controller.refreshConnection
                                      : null,
                                  onCancelSend: controller.canCancelMessage(m)
                                      ? () => controller.cancelQueuedMessage(m)
                                      : null,
                                  onReply: () => controller.setReplyTarget(m),
                                  unanswered:
                                      m.unanswered &&
                                      controller.deliveryState(m) == null,
                                  onRemoveOutgoing:
                                      m.turnId == null &&
                                          (m.unanswered ||
                                              controller.deliveryState(m) !=
                                                  null) &&
                                          controller.deliveryState(m) !=
                                              OutboxState.sending &&
                                          controller.deliveryState(m) !=
                                              OutboxState.queued
                                      ? () => deleteRound(m)
                                      : null,
                                  onDeleteRound: m.turnId == null
                                      ? null
                                      : () => deleteRound(m),
                                  showDateDivider:
                                      !messenger && showDateDivider,
                                  dateKey: m.dateKey,
                                )
                              : HimMessage(
                                  c: c,
                                  time: m.time,
                                  prefs: prefs,
                                  profileDisplayName: profileDisplayName,
                                  profileAvatarBytes: profileAvatarBytes,
                                  text: m.text,
                                  displayText: m.displayText,
                                  quotedText: m.quotedText,
                                  quotedAuthor: quoteAuthor,
                                  showDateDivider:
                                      !messenger && showDateDivider,
                                  dateKey: m.dateKey,
                                  onReply: () => controller.setReplyTarget(m),
                                  onDeleteRound: m.turnId == null
                                      ? null
                                      : () => deleteRound(m),
                                  sticker: m.sticker,
                                  animate: m.animate,
                                  onRevealStarted: m.animate
                                      ? () => controller.markRevealStarted(m)
                                      : null,
                                  onRevealSkipped: m.animate
                                      ? controller.skipReveal
                                      : null,
                                )),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            if (!messenger && controller.replyTarget != null)
              ReplyPreviewBar(
                c: c,
                text:
                    controller.replyQuote?.focusText ??
                    controller.replyTarget!.text,
                label: l10n.chatReplyTo(
                  controller.replyTarget!.role == 'you'
                      ? l10n.chatRoleYou
                      : profileDisplayName,
                ),
                onCancel: controller.clearReplyTarget,
              ),
            Composer(
              key: ValueKey(controller.draft),
              draft: controller.draft,
              replyPreview: messenger && controller.replyTarget != null
                  ? MessengerReplyPreview(
                      c: c,
                      text:
                          controller.replyQuote?.focusText ??
                          controller.replyTarget!.text,
                      author: controller.replyTarget!.role == 'you'
                          ? (userName.isNotEmpty ? userName : l10n.chatRoleYou)
                          : profileDisplayName,
                      onCancel: controller.clearReplyTarget,
                    )
                  : null,
              c: c,
              bubbleOpacity: prefs.chatBubbleOpacity,
              fontSize: prefs.fontSize,
              characterName: profileDisplayName,
              sending: backendBusy,
              generating: controller.canStopGeneration,
              onStopGeneration: controller.controlBusy
                  ? null
                  : () => controlAction(controller.stopGeneration),
              onOpenAttach: onOpenAttach,
              onSend: controller.send,
              onVoiceRecordStart: onVoiceRecordStart,
              onVoiceRecordStop: onVoiceRecordStop,
              onVoiceRecordCancel: onVoiceRecordCancel,
            ),
          ],
        ),
        if (showJumpToLatest)
          Positioned(
            left: letter ? null : 0,
            right: letter ? 16 : 0,
            bottom: letter ? 84 : 70,
            child: letter
                ? JumpToLatestButton(
                    c: c,
                    unreadCount: unreadHimCount,
                    onPressed: controller.scrollToBottom,
                  )
                : Center(
                    child: JumpToLatestButton(
                      c: c,
                      unreadCount: unreadHimCount,
                      onPressed: controller.scrollToBottom,
                    ),
                  ),
          ),
      ],
    );
  }
}
