import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/app_models.dart';
import '../../models/inline_display.dart';
import '../../models/session_scope.dart';
import '../../services/backend_client.dart';
import '../chat_history_reconciliation.dart';
import '../../models/chat_history_display.dart';
import '../chat/chat_turn_ordering.dart';

import 'chat_runtime_state.dart';

class ChatHistoryCallbacks {
  ChatHistoryCallbacks({
    required this.notifyListeners,
    required this.internalCaptureScope,
    required this.internalWithLiveGrant,
    required this.internalSettleSend,
    required this.scrollToBottom,
    required this.internalFollowIncoming,
    required this.internalSplitSegments,
  });
  final void Function() notifyListeners;
  final SessionScope Function(int generation) internalCaptureScope;
  final Future<T> Function<T>({
    required SessionScope scope,
    required int generation,
    required Future<T> Function(PresenceSessionGrant grant) call,
  })
  internalWithLiveGrant;
  final bool Function({int? userId, String? requestId}) internalSettleSend;
  final void Function({bool animate}) scrollToBottom;
  final void Function(int unread) internalFollowIncoming;
  final List<String> Function(String text) internalSplitSegments;
}

class ChatHistory {
  ChatHistory(this.runtime, this.callbacks);
  final ChatRuntimeState runtime;
  final ChatHistoryCallbacks callbacks;

  Future<void> loadHistory({
    bool reconcileLocal = false,
    bool backgroundRefresh = false,
  }) => runtime.session.historyRead ??=
      internalReadHistory(
        reconcileLocal: reconcileLocal,
        backgroundRefresh: backgroundRefresh,
      ).whenComplete(() {
        runtime.session.historyRead = null;
        internalFlushHistoryRefresh();
      });

  void internalFlushHistoryRefresh() {
    if (!runtime.session.takeDeferredHistoryFlush(
      loadingMoreHistory: runtime.loadingMoreHistory,
    )) {
      return;
    }
    unawaited(loadHistory(reconcileLocal: true, backgroundRefresh: true));
  }

  Future<void> internalReadHistory({
    required bool reconcileLocal,
    required bool backgroundRefresh,
  }) async {
    // Silent refresh waits for an in-flight send; a user refresh still
    // applies so missed remote turns are not stuck behind the pending bubble.
    if (runtime.session.shouldHoldHistoryRead(
      backgroundRefresh: backgroundRefresh,
      loadingMoreHistory: runtime.loadingMoreHistory,
    )) {
      runtime.session.deferHistoryRefresh();
      return;
    }
    if (runtime.session.disposed) return;
    final token = runtime.accessToken;
    if (runtime.loadingHistory || token == null) return;
    final backend = runtime.backend();
    final generation = runtime.session.generation;
    final rereadLoaded = runtime.controlRereadDates;
    runtime.controlRereadDates = false;
    final previousSnapshot = List<ChatMessage>.of(runtime.history);
    final localSnapshot = List<ChatMessage>.of(runtime.sent);
    final silent = backgroundRefresh && runtime.historyLoaded;
    if (!silent) {
      runtime.loadingHistory = true;
      runtime.historyError = null;
      callbacks.notifyListeners();
    }
    try {
      final scope = callbacks.internalCaptureScope(generation);
      final dates = (await callbacks.internalWithLiveGrant(
        scope: scope,
        generation: generation,
        call: (grant) => backend.loadChatLogDates(
          token: token,
          sessionId: grant.sessionId,
          characterId: runtime.deliveryCharId(),
        ),
      )).dates;
      if (runtime.session.isStale(generation)) return;
      final loaded = <String>[];
      var messages = <ChatMessage>[];
      var exhausted = dates.isEmpty;
      if (dates.isNotEmpty) {
        final today = internalDateKey(DateTime.now());
        var firstDate = dates.contains(today) ? today : dates.first;
        var day = await callbacks.internalWithLiveGrant(
          scope: scope,
          generation: generation,
          call: (grant) => backend.loadChatLogDay(
            firstDate,
            token: token,
            sessionId: grant.sessionId,
            characterId: runtime.deliveryCharId(),
          ),
        );
        messages = internalMessagesFromDay(day);
        loaded.add(firstDate);
        // 首屏只取当天一页；不足 10 条的旧日页延后到首屏后后台补。
        final index = dates.indexOf(firstDate);
        final previous = index >= 0 && index + 1 < dates.length
            ? dates[index + 1]
            : null;
        if (internalConversationCount(messages) < 10 && previous != null) {
          day = await callbacks.internalWithLiveGrant(
            scope: scope,
            generation: generation,
            call: (grant) => backend.loadChatLogDay(
              previous,
              token: token,
              sessionId: grant.sessionId,
              characterId: runtime.deliveryCharId(),
            ),
          );
          messages = [...internalMessagesFromDay(day), ...messages];
          loaded.insert(0, previous);
          firstDate = previous;
        }
        final earliest = dates.indexOf(firstDate);
        exhausted = earliest < 0 || earliest >= dates.length - 1;
      }
      if (runtime.session.isStale(generation) ||
          runtime.accessToken != token ||
          !identical(runtime.backend(), backend)) {
        return;
      }
      if (runtime.session.shouldAbandonHistoryApply(
        backgroundRefresh: backgroundRefresh,
        localMutated:
            !listEquals(localSnapshot, runtime.sent) ||
            !listEquals(previousSnapshot, runtime.history),
      )) {
        runtime.session.deferHistoryRefresh();
        return;
      }
      // Only server evidence can settle a send. Reconciliation also returns
      // retained local failures, whose request_id is not a receipt.
      for (final m in messages) {
        if (m.role == 'him' && m.requestId != null) {
          callbacks.internalSettleSend(requestId: m.requestId);
        }
      }
      if (reconcileLocal) {
        // A row with no dateKey is local content the server has not dated yet
        // (synchronous HTTP reply, upload preview, sticker). It belongs to the
        // reconciled window: the `older` filter below drops it, so excluding it
        // here would delete it from the transcript on the next refresh.
        messages = reconcileChatHistory(
          messages,
          runtime.history
              .where((m) => m.dateKey == null || loaded.contains(m.dateKey))
              .toList(),
          List<ChatMessage>.of(runtime.sent),
          runtime.sent,
        );
      }

      if (rereadLoaded) {
        for (final date
            in runtime.loadedDates
                .where((date) => !loaded.contains(date) && dates.contains(date))
                .toList()) {
          final day = await callbacks.internalWithLiveGrant(
            scope: scope,
            generation: generation,
            call: (grant) => backend.loadChatLogDay(
              date,
              token: token,
              sessionId: grant.sessionId,
              characterId: runtime.deliveryCharId(),
            ),
          );
          if (runtime.session.isStale(generation)) return;
          messages = [...internalMessagesFromDay(day), ...messages];
          loaded.insert(0, date);
        }
        loaded.sort();
        // Turn-aware ordering, not a bare timestamp sort: a user row whose
        // clock fell back to the reply completion time must not let its
        // (earlier) tool rows jump ahead of it on a multi-day reread.
        messages = internalOrderByTurnGroups(messages, (row) => row.timestamp);
      }
      final older = runtime.history
          .where(
            (m) =>
                m.dateKey != null &&
                !loaded.contains(m.dateKey) &&
                dates.contains(m.dateKey),
          )
          .toList();
      loaded.insertAll(
        0,
        runtime.loadedDates.where(
          (d) => !loaded.contains(d) && dates.contains(d),
        ),
      );
      final merged = [...older, ...messages];
      final nextNoMore = loaded.isEmpty
          ? exhausted
          : dates.indexOf(loaded.first) == dates.length - 1;
      final unchanged =
          silent &&
          internalSameVisibleHistory(runtime.history, merged) &&
          listEquals(runtime.availableDates, dates) &&
          listEquals(runtime.loadedDates, loaded) &&
          runtime.noMoreHistory == nextNoMore;
      runtime.history
        ..clear()
        ..addAll(merged);
      runtime.availableDates
        ..clear()
        ..addAll(dates);
      runtime.loadedDates
        ..clear()
        ..addAll(loaded);
      runtime.noMoreHistory = nextNoMore;
      runtime.historyLoaded = true;
      if (!reconcileLocal) {
        runtime.visibleMessageLimit =
            ChatRuntimeState.initialVisibleMessageCount;
      }
      if (unchanged) return;
      callbacks.notifyListeners();
      if (!silent && previousSnapshot.isEmpty && localSnapshot.isEmpty) {
        callbacks.scrollToBottom(animate: false);
      } else {
        callbacks.internalFollowIncoming(0);
      }
    } on BackendException catch (e) {
      if (e.isSessionNotFound) runtime.onSessionInvalidated?.call();
      if (runtime.session.isCurrent(generation)) {
        runtime.historyError = e.message;
      }
    } catch (e) {
      if (runtime.session.isCurrent(generation)) {
        runtime.historyError = e.toString();
      }
    } finally {
      runtime.loadingHistory = false;
      if (!runtime.session.disposed && !silent) callbacks.notifyListeners();
    }
  }

  bool internalSameVisibleHistory(List<ChatMessage> a, List<ChatMessage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (left.id != right.id ||
          left.role != right.role ||
          left.text != right.text ||
          left.displayText != right.displayText ||
          left.quotedText != right.quotedText ||
          left.quotedLabel != right.quotedLabel ||
          left.time != right.time ||
          left.dateKey != right.dateKey ||
          left.unanswered != right.unanswered ||
          left.turnId != right.turnId ||
          left.requestId != right.requestId ||
          left.failed != right.failed ||
          left.uncertain != right.uncertain ||
          left.toolActivity?.status != right.toolActivity?.status ||
          left.toolActivity?.eventId != right.toolActivity?.eventId ||
          left.attachments.length != right.attachments.length) {
        return false;
      }
    }
    return true;
  }

  Future<void> loadOlderHistory() async {
    final token = runtime.accessToken;
    if (token == null ||
        runtime.loadingHistory ||
        runtime.loadingMoreHistory ||
        runtime.noMoreHistory ||
        runtime.loadedDates.isEmpty ||
        runtime.availableDates.isEmpty) {
      return;
    }
    final generation = runtime.session.generation;
    final backend = runtime.backend();
    final earliestIndex = runtime.availableDates.indexOf(
      runtime.loadedDates.first,
    );
    final targetIndex = earliestIndex + 1;
    if (earliestIndex < 0 || targetIndex >= runtime.availableDates.length) {
      runtime.noMoreHistory = true;
      callbacks.notifyListeners();
      return;
    }
    runtime.loadingMoreHistory = true;
    runtime.historyError = null;
    callbacks.notifyListeners();
    try {
      final day = await callbacks.internalWithLiveGrant(
        scope: callbacks.internalCaptureScope(generation),
        generation: generation,
        call: (grant) => backend.loadChatLogDay(
          runtime.availableDates[targetIndex],
          token: token,
          sessionId: grant.sessionId,
          characterId: runtime.deliveryCharId(),
        ),
      );
      if (runtime.session.isStale(generation) ||
          runtime.accessToken != token ||
          !identical(runtime.backend(), backend)) {
        return;
      }
      runtime.history.insertAll(0, internalMessagesFromDay(day));
      runtime.loadedDates.insert(0, runtime.availableDates[targetIndex]);
      runtime.noMoreHistory = targetIndex >= runtime.availableDates.length - 1;
      callbacks.notifyListeners();
    } on BackendException catch (e) {
      if (e.isSessionNotFound) runtime.onSessionInvalidated?.call();
      runtime.historyError = e.message;
    } catch (e) {
      runtime.historyError = e.toString();
    } finally {
      runtime.loadingMoreHistory = false;
      if (!runtime.session.disposed) {
        callbacks.notifyListeners();
        internalFlushHistoryRefresh();
      }
    }
  }

  bool internalHistoryContainsIdentity(
    String identity, {
    required String content,
  }) {
    final counts = <String, int>{};
    for (final row in runtime.replyStores.expand((rows) => rows)) {
      if (row.role == 'him' && row.turnId == identity && row.text.isNotEmpty) {
        counts.update(row.text, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    if (content.trim().isEmpty) return false;
    for (final part in callbacks.internalSplitSegments(content)) {
      final count = counts[part] ?? 0;
      if (count == 0) return false;
      counts[part] = count - 1;
    }
    return true;
  }

  /// HTTP, poll and reveal share one occurrence-aware paragraph merge.
  /// A turn is a search boundary, not a single bubble or a content hash.
  List<ChatMessage> internalMergeIncomingRows(List<ChatMessage> incoming) {
    final used = <int>{};
    final fresh = <ChatMessage>[];
    for (final row in incoming) {
      var matched = false;
      if (row.role == 'him' &&
          row.turnId?.isNotEmpty == true &&
          (row.text.isNotEmpty ||
              row.artifacts.isNotEmpty ||
              row.sticker != null)) {
        for (final store in runtime.replyStores) {
          for (var i = 0; i < store.length; i++) {
            final prior = store[i];
            if (used.contains(prior.id) ||
                prior.role != row.role ||
                prior.turnId != row.turnId ||
                prior.text != row.text ||
                prior.sticker?.dataUrl != row.sticker?.dataUrl ||
                !listEquals(
                  prior.artifacts.map((a) => a.id).toList(),
                  row.artifacts.map((a) => a.id).toList(),
                )) {
              continue;
            }
            used.add(prior.id);
            if (row.displayText != null) {
              store[i] = prior.copyWith(displayText: row.displayText);
            }
            matched = true;
            break;
          }
          if (matched) break;
        }
      }
      if (!matched) fresh.add(row);
    }
    return fresh;
  }

  String internalFingerprint(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  bool internalIsRecentReply(String text, {String? msgId}) {
    final now = DateTime.now();
    runtime.recentReplies.removeWhere(
      (_, at) => now.difference(at) > const Duration(seconds: 45),
    );
    runtime.recentIdsByFingerprint.removeWhere(
      (key, _) => !runtime.recentReplies.containsKey(key),
    );
    final key = internalFingerprint(text);
    if (!runtime.recentReplies.containsKey(key)) return false;
    return msgId == null ||
        !runtime.recentIdsByFingerprint.containsKey(key) ||
        runtime.recentIdsByFingerprint[key] == msgId;
  }

  void internalRememberReply(String text, {String? msgId}) {
    final key = internalFingerprint(text);
    if (key.isEmpty) return;
    runtime.recentReplies[key] = DateTime.now();
    if (msgId == null) {
      runtime.recentIdsByFingerprint.remove(key);
    } else {
      runtime.recentIdsByFingerprint[key] = msgId;
    }
  }

  bool internalMatchesLoadedHistory(String text) {
    final parts = callbacks.internalSplitSegments(text);
    if (parts.isEmpty) return false;
    final historyFingerprints = runtime.history
        .where((message) => message.role == 'him')
        .map((message) => internalFingerprint(message.text))
        .toSet();
    return parts.every(historyFingerprints.contains);
  }

  bool internalShouldAppendSynchronousReply(BackendChatResponse response) {
    void register(String id) {
      runtime.syncReplyIds.add(id);
      while (runtime.syncReplyIds.length > 200) {
        runtime.syncReplyIds.remove(runtime.syncReplyIds.first);
      }
    }

    final msgId = response.msgId;
    final turnId = response.turnId;
    if (msgId != null) register(msgId);
    if (turnId != null) register(turnId);
    if (msgId != null || turnId != null) {
      final id = msgId ?? turnId!;
      if ((msgId != null && runtime.seenIds.contains(msgId)) ||
          (turnId != null && runtime.seenIds.contains(turnId)) ||
          internalIsRecentReply(response.reply, msgId: id)) {
        return false;
      }
      internalRememberReply(response.reply, msgId: id);
      return true;
    }
    if (internalIsRecentReply(response.reply)) return false;
    internalRememberReply(response.reply);
    return true;
  }

  List<ChatMessage> internalMessagesFromDay(ChatLogDay day) {
    DateTime? historyTime(ChatLogEntry entry) {
      if (entry.timestamp != null) return entry.timestamp;
      final clock = RegExp(r'^\d{2}:\d{2}').firstMatch(entry.time)?.group(0);
      return clock == null
          ? null
          : DateTime.tryParse('${day.date}T$clock:59.999');
    }

    final seenTurns = <String>{};
    final seenEvents = <String>{};
    final messages = <ChatMessage>[
      for (final entry in day.entries) ...[
        if (entry.toolActivity != null &&
            seenEvents.add(entry.toolActivity!.eventId))
          ChatMessage(
            role: 'tool',
            text: entry.toolActivity!.name,
            time: entry.time,
            dateKey: day.date,
            toolActivity: entry.toolActivity,
            // Grouping identity (Phase B): without it the row could not be
            // anchored to its turn and sorted by its raw start time alone,
            // which placed it ahead of the user bubble that caused it.
            turnId: entry.turnId ?? entry.toolActivity!.turnId,
            userTurnId: entry.userTurnId,
            requestId: entry.requestId ?? entry.toolActivity!.requestId,
            timestamp: historyTime(entry),
          ),
        if ((entry.user.trim().isNotEmpty ||
                entry.mediaRefs.any((ref) => ref.isImage)) &&
            !entry.legacyUserOnly &&
            !(entry.assistant.trim().isEmpty &&
                (runtime.outboxRows[entry.requestId]?.hiddenOnRestore == true ||
                    runtime.restoredUnknownRequestIds.contains(
                      entry.requestId,
                    ))))
          ChatMessage(
            role: 'you',
            // Sidecar first (reply-context boundary, step 1): a projected
            // reply_to means the body is already clean and the quote comes
            // from structured data; the envelope regex is only a fallback
            // for pre-sidecar payloads.
            text: historyUserDisplayResolved(entry.user, entry.replyTo).text,
            quotedText: historyUserDisplayResolved(
              entry.user,
              entry.replyTo,
            ).quote,
            quotedLabel:
                historyUserDisplayResolved(entry.user, entry.replyTo).quote ==
                    null
                ? null
                : 'reply',
            time: entry.time,
            dateKey: day.date,
            turnId: entry.turnId,
            userTurnId: entry.userTurnId,
            requestId: entry.requestId,
            timestamp: entry.userTimestamp ?? historyTime(entry),
            unanswered:
                entry.turnId == null &&
                entry.assistant.trim().isEmpty &&
                entry.artifacts.isEmpty,
            mediaRefs: entry.mediaRefs,
          ),
        if (entry.turnId?.isNotEmpty == true &&
            entry.assistant.trim().isNotEmpty &&
            entry.entryKind != 'narration' &&
            seenTurns.add(entry.turnId!))
          ChatMessage(
            role: 'reasoning',
            text: entry.turnId!,
            time: '',
            timestamp: historyTime(entry),
            turnId: entry.turnId,
            userTurnId: entry.userTurnId,
            dateKey: day.date,
          ),
        for (final part in internalSplitHistory(
          entry.assistant,
        ).asMap().entries)
          ChatMessage(
            role: entry.entryKind == 'narration' ? 'narration' : 'him',
            text: part.value,
            requestId: entry.requestId,
            timestamp: historyTime(entry),
            turnId: entry.turnId,
            userTurnId: entry.userTurnId,
            displayText: inlineDisplayParts(
              entry.assistant,
              entry.assistantDisplayText,
              internalSplitHistory(entry.assistant),
            )[part.key],
            time: entry.time,
            dateKey: day.date,
          ),
        if (entry.artifacts.isNotEmpty)
          ChatMessage(
            role: 'him',
            text: '',
            turnId: entry.turnId,
            userTurnId: entry.userTurnId,
            time: entry.time,
            dateKey: day.date,
            artifacts: entry.artifacts,
            timestamp: historyTime(entry),
          ),
      ],
    ];
    final knownEpochs = {
      for (final entry in day.entries) ...[
        if (entry.timestamp != null) entry.timestamp!,
        if (entry.userTimestamp != null) entry.userTimestamp!,
      ],
    };
    final turnClocks = {
      for (final entry in day.entries)
        if (entry.turnId != null) entry.turnId!: entry.time,
    };
    DateTime orderTime(ChatMessage row) {
      if (knownEpochs.contains(row.timestamp)) return row.timestamp;
      final time = row.time.isEmpty ? turnClocks[row.turnId] : row.time;
      final minute = time != null && time.length >= 5
          ? time.substring(0, 5)
          : '23:59';
      // Legacy minute precision cannot prove sub-minute order. Keep its ties
      // stable, after known epochs in that minute.
      return DateTime.tryParse('${day.date}T$minute:59.999') ?? DateTime(9999);
    }

    return internalOrderByTurnGroups(messages, orderTime);
  }

  List<ChatMessage> internalOrderByTurnGroups(
    List<ChatMessage> input,
    DateTime Function(ChatMessage) clock,
  ) => orderRowsByTurnGroups(input, clock);

  List<String> internalSplitHistory(String text) {
    final value = text.trim();
    if (value.isEmpty) return const [];
    if (AttachmentPlaceholder.parse(value) != null) return [value];
    return callbacks.internalSplitSegments(value);
  }

  int internalConversationCount(List<ChatMessage> messages) =>
      messages.where((m) => m.role == 'you' || m.role == 'him').length;

  String internalDateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String internalNowLabel() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }
}
