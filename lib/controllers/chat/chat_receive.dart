import 'dart:async';

import '../../models/app_models.dart';
import '../../models/chat_artifact.dart';
import '../../models/inline_display.dart';
import '../../models/session_scope.dart';
import '../../models/vault_models.dart';
import '../../services/backend_client.dart';

import 'chat_runtime_state.dart';

class ChatReceiveCallbacks {
  ChatReceiveCallbacks({
    required this.internalSettleSend,
    required this.internalObserveReplyApply,
    required this.internalDateKey,
    required this.internalMergeIncomingRows,
    required this.internalRememberReply,
    required this.notifyListeners,
    required this.internalFollowIncoming,
    required this.internalReplayPendingEnvelopes,
    required this.internalCaptureScope,
    required this.internalHistoryContainsIdentity,
    required this.internalIsRecentReply,
    required this.internalMatchesLoadedHistory,
    required this.internalSplitSegments,
    required this.internalAppendSegments,
    required this.internalAppendSticker,
    required this.internalAppendArtifacts,
    required this.internalSynthesizeAndPlay,
    this.onCredentialRequest,
  });
  final bool Function({int? userId, String? requestId}) internalSettleSend;
  final void Function(String? requestId) internalObserveReplyApply;
  final String Function(DateTime date) internalDateKey;
  final List<ChatMessage> Function(List<ChatMessage> incoming)
  internalMergeIncomingRows;
  final void Function(String text, {String? msgId}) internalRememberReply;
  final void Function() notifyListeners;
  final void Function(int unread) internalFollowIncoming;
  final Future<void> Function() internalReplayPendingEnvelopes;
  final SessionScope Function(int generation) internalCaptureScope;
  final bool Function(String identity, {required String content})
  internalHistoryContainsIdentity;
  final bool Function(String text, {String? msgId}) internalIsRecentReply;
  final bool Function(String text) internalMatchesLoadedHistory;
  final List<String> Function(String text) internalSplitSegments;
  final Future<void> Function(
    List<String> parts, {
    String? time,
    List<String?>? displayParts,
    String? turnId,
    DateTime? timestamp,
  })
  internalAppendSegments;
  final Future<void> Function(StickerPayload sticker, {String? time})
  internalAppendSticker;
  final Future<void> Function(
    List<ChatArtifact> artifacts, {
    String? time,
    String? turnId,
  })
  internalAppendArtifacts;
  final Future<void> Function(String text) internalSynthesizeAndPlay;

  /// Vault fill-in request events from the poll queue (PR-4). Optional so
  /// chat-only test harnesses keep working without a vault attached.
  final void Function(CredentialRequest request)? onCredentialRequest;
}

class ChatReceive {
  ChatReceive(this.runtime, this.callbacks);
  final ChatRuntimeState runtime;
  final ChatReceiveCallbacks callbacks;

  /// Wired by the composition root after construction (constructor
  /// parameters are not visible to field initializers). Takes precedence
  /// over [ChatReceiveCallbacks.onCredentialRequest].
  void Function(CredentialRequest request)? onCredentialRequest;

  void internalApplyRealtimeFinal(Map<String, dynamic> message) {
    if (!runtime.pollingEnabled || runtime.session.disposed) return;
    final envelope = PendingMobileEnvelope.fromJson(message);
    if (runtime.conversationControl.hidden.contains(envelope.identity)) return;
    if (envelope.charId != runtime.deliveryCharId() ||
        message['user_id'] != runtime.deliveryOwner()) {
      return;
    }
    if (envelope.requestId != null) {
      final matchesSend = [
        ...runtime.sent,
        ...runtime.history,
      ].any((row) => row.role == 'you' && row.requestId == envelope.requestId);
      callbacks.internalSettleSend(requestId: envelope.requestId);
      if (matchesSend) {
        runtime.himTyping = false;
        for (final store in [runtime.sent, runtime.history]) {
          for (var i = 0; i < store.length; i++) {
            final row = store[i];
            if (row.requestId != envelope.requestId) continue;
            if (row.role == 'you') {
              store[i] = row.copyWith(turnId: envelope.identity);
            } else if (row.role == 'reasoning') {
              store[i] = ChatMessage(
                id: row.id,
                role: row.role,
                text: envelope.identity ?? '',
                time: row.time,
                timestamp: row.timestamp,
                dateKey: row.dateKey,
                turnId: envelope.identity,
                requestId: row.requestId,
              );
            }
          }
        }
      }
    }
    callbacks.internalObserveReplyApply(envelope.requestId);
    final date = envelope.timestamp == null
        ? null
        : callbacks.internalDateKey(envelope.timestamp!);
    if (runtime.historyLoaded &&
        runtime.loadedDates.isNotEmpty &&
        date != null &&
        date.compareTo(runtime.loadedDates.first) < 0) {
      // Older pages remain available through the ordinary lazy day history.
      return;
    }
    final fresh = callbacks.internalMergeIncomingRows(
      internalPendingRows(envelope),
    );
    final key = date == null ? null : '$date ${envelope.toChatMessage().time}';
    final historyPosition = key == null
        ? -1
        : runtime.history.indexWhere(
            (row) =>
                row.dateKey != null &&
                '${row.dateKey} ${row.time}'.compareTo(key) > 0,
          );
    if (historyPosition >= 0) {
      runtime.history.insertAll(historyPosition, fresh);
    } else {
      final sentPosition = envelope.timestamp == null
          ? -1
          : runtime.sent.indexWhere(
              (row) => row.timestamp.isAfter(envelope.timestamp!),
            );
      runtime.sent.insertAll(
        sentPosition < 0 ? runtime.sent.length : sentPosition,
        fresh,
      );
    }
    callbacks.internalRememberReply(envelope.content, msgId: envelope.identity);
    callbacks.notifyListeners();
    if (fresh.isNotEmpty) callbacks.internalFollowIncoming(fresh.length);
  }

  Future<void> activateMobile({
    ChatDeliverySource source = ChatDeliverySource.live,
  }) async {
    final token = runtime.accessToken;
    if (token == null) return;
    final generation = runtime.session.generation;
    final origin = runtime.deliveryOrigin()?.trim();
    final owner = runtime.deliveryOwner()?.trim();
    final epoch = runtime.receiveEpoch;
    runtime.receivingBackend = runtime.backend();
    try {
      final result = await runtime.backend().activateMobile(token: token);
      if (epoch != runtime.receiveEpoch ||
          internalStaleDelivery(generation, origin, owner)) {
        return;
      }
      if (!result.ok || !result.active) {
        runtime.mobileActive = false;
        runtime.mobileError = result.error ?? 'mobile channel is not active';
        callbacks.notifyListeners();
        return;
      }
      runtime.pollFailures = 0;
      runtime.mobileActive = result.active;
      runtime.mobileError = null;
      callbacks.notifyListeners();
      try {
        await pollIfBackgroundUnavailable(source: source);
      } catch (e) {
        if (epoch != runtime.receiveEpoch ||
            internalStaleDelivery(generation, origin, owner)) {
          return;
        }
        runtime.syncError = e.toString();
        callbacks.notifyListeners();
      }
    } on BackendRequestCancelled {
      return;
    } on BackendException catch (e) {
      if (epoch != runtime.receiveEpoch ||
          internalStaleDelivery(generation, origin, owner)) {
        return;
      }
      runtime.mobileActive = false;
      runtime.mobileError = e.message;
      callbacks.notifyListeners();
    } catch (e) {
      if (epoch != runtime.receiveEpoch ||
          internalStaleDelivery(generation, origin, owner)) {
        return;
      }
      runtime.mobileActive = false;
      runtime.mobileError = e.toString();
      callbacks.notifyListeners();
    }
  }

  Future<void> pollIfBackgroundUnavailable({
    ChatDeliverySource source = ChatDeliverySource.live,
  }) async {
    final existing = runtime.foregroundDelivery;
    if (existing != null) return existing;
    final generation = runtime.session.generation;
    final epoch = runtime.receiveEpoch;
    late final Future<void> work;
    work =
        (() async {
          // Native ack and Flutter presentation are separate stages.
          await callbacks.internalReplayPendingEnvelopes();
          if (runtime.session.isStale(generation) ||
              epoch != runtime.receiveEpoch) {
            return;
          }
          final backgroundRunning = await runtime.relay
              .isBackgroundServiceRunning()
              .timeout(const Duration(seconds: 2), onTimeout: () => false);
          if (runtime.session.isStale(generation) ||
              epoch != runtime.receiveEpoch) {
            return;
          }
          await pollMobile(source: source, animate: !backgroundRunning);
        })().whenComplete(() {
          if (identical(runtime.foregroundDelivery, work)) {
            runtime.foregroundDelivery = null;
          }
        });
    runtime.foregroundDelivery = work;
    await work;
  }

  Future<void> pollMobile({
    ChatDeliverySource source = ChatDeliverySource.live,
    bool? animate,
  }) async {
    final token = runtime.accessToken;
    if (runtime.pollingMobile || token == null) return;
    runtime.pollingMobile = true;
    final generation = runtime.session.generation;
    final origin = runtime.deliveryOrigin()?.trim();
    final owner = runtime.deliveryOwner()?.trim();
    final epoch = runtime.receiveEpoch;
    bool stale() =>
        epoch != runtime.receiveEpoch ||
        internalStaleDelivery(generation, origin, owner);
    runtime.receivingBackend = runtime.backend();
    var requesting = false;
    try {
      await internalBindDeliveryScope();
      if (stale()) return;
      internalSyncDeliveryScope(origin, owner);
      final persistedSeq = await runtime.settings.loadLastAckedMobileSeq();
      if (stale()) return;
      if (persistedSeq == null) {
        runtime.lastAckedMobileSeq = null;
      } else if (runtime.lastAckedMobileSeq == null ||
          persistedSeq > runtime.lastAckedMobileSeq!) {
        runtime.lastAckedMobileSeq = persistedSeq;
      }
      final persistedSeen = await runtime.settings.loadSeenMobileMessageIds();
      if (stale()) return;
      for (final id in persistedSeen) {
        if (id.isNotEmpty && !runtime.seenIds.contains(id)) {
          runtime.seenIds.add(id);
        }
      }
      while (runtime.seenIds.length > 200) {
        runtime.seenIds.removeAt(0);
      }
      // A healthy empty inbox may otherwise look offline for another 25s.
      final longPoll =
          source == ChatDeliverySource.live &&
          !runtime.probeAfterNetworkChange &&
          runtime.pollFailures == 0 &&
          runtime.mobileError == null;
      requesting = true;
      final result = await runtime.backend().pollMobile(
        token: token,
        after: runtime.lastAckedMobileSeq,
        limit: 50,
        waitSeconds: longPoll ? 25 : 0,
      );
      if (stale()) return;
      if (!result.ok || !result.active) {
        runtime.mobileActive = false;
        runtime.mobileError = result.error ?? 'mobile channel is not active';
        callbacks.notifyListeners();
        return;
      }
      // Reachability is known before local persistence or acknowledgement.
      requesting = false;
      runtime.probeAfterNetworkChange = false;
      runtime.pollFailures = 0;
      runtime.mobileActive = true;
      runtime.mobileError = null;
      final messages = result.messages;
      // The complete inbox is durable before seen state, UI mutation or server ACK.
      await runtime.settings.stashPendingMobileEnvelopes(
        [for (final message in messages) message.toQueueItemJson()],
        origin: origin,
        owner: owner,
      );
      if (stale()) return;
      // Vault fill-in request events share the queue but are not chat
      // messages: route them to the vault and keep them out of the chat
      // classification below. They are still acked via maxSeq over the
      // full [messages] list at the end.
      final chatMessages = <MobilePollMessage>[];
      for (final message in messages) {
        final request = message.credentialRequest;
        if (request != null) {
          (onCredentialRequest ?? callbacks.onCredentialRequest)?.call(request);
        } else {
          chatMessages.add(message);
        }
      }
      // Reconcile unknown-outcome sends by the request_id the server echoes.
      var settled = false;
      for (final message in chatMessages) {
        final rid = message.requestId;
        if (rid != null &&
            message.charId == runtime.deliveryCharId() &&
            message.userId == runtime.deliveryOwner() &&
            callbacks.internalSettleSend(requestId: rid)) {
          settled = true;
        }
      }

      if (settled) callbacks.notifyListeners();
      final scope = callbacks.internalCaptureScope(generation);
      final fresh = <MobilePollMessage>[];
      for (final message in chatMessages) {
        if (!scope.acceptsMessageChar(message.charId)) {
          continue;
        }
        if (message.id.isNotEmpty) {
          final known =
              runtime.seenIds.contains(message.id) ||
              runtime.syncReplyIds.contains(message.id) ||
              callbacks.internalHistoryContainsIdentity(
                message.id,
                content: message.content,
              );
          if (!runtime.seenIds.contains(message.id)) {
            runtime.seenIds.add(message.id);
            if (runtime.seenIds.length > 200) runtime.seenIds.removeAt(0);
          }
          if (known ||
              callbacks.internalIsRecentReply(
                message.content,
                msgId: message.id,
              )) {
            continue;
          }
          callbacks.internalRememberReply(message.content, msgId: message.id);
        } else {
          if (source != ChatDeliverySource.live &&
                  callbacks.internalMatchesLoadedHistory(message.content) ||
              callbacks.internalIsRecentReply(message.content)) {
            continue;
          }
          callbacks.internalRememberReply(message.content);
        }
        fresh.add(message);
      }
      // All characters were parked before classification: the cursor remains
      // origin+owner scoped without dropping another character on ACK.
      // Only a turn observed while actively polling is live. Initial hydration
      // and foreground recovery must never enter the reveal queue. A large
      // batch is also rendered atomically as a final safety valve.
      final shouldAnimate =
          source == ChatDeliverySource.live &&
          (animate ?? true) &&
          !internalContainsStaleDelivery(fresh) &&
          internalStaticBubbleCount(fresh) <= 10;
      internalAppendMobileMessages(fresh, animate: shouldAnimate);
      if (fresh.isNotEmpty) {
        runtime.mobileReceivedCount += fresh.length;
        runtime.lastMobileContent = fresh.last.content;
      }
      callbacks.notifyListeners();
      if (stale()) return;
      if (runtime.seenIds.isNotEmpty) {
        await runtime.settings.saveSeenMobileMessageIds(
          List.unmodifiable(runtime.seenIds),
          origin: origin,
          owner: owner,
        );
      }
      if (stale()) return;
      int? maxSeq;
      for (final message in messages) {
        final seq = message.seq;
        if (seq != null && (maxSeq == null || seq > maxSeq)) maxSeq = seq;
      }
      if (maxSeq != null) {
        await runtime.backend().ackMobile(token: token, ackSeq: maxSeq);
        if (stale()) return;
        await runtime.settings.saveLastAckedMobileSeq(
          maxSeq,
          origin: origin,
          owner: owner,
        );
        if (stale()) return;
        runtime.lastAckedMobileSeq = maxSeq;
      }
      if (runtime.syncError != null) {
        runtime.syncError = null;
        callbacks.notifyListeners();
      }
    } on BackendRequestCancelled {
      return;
    } catch (e) {
      if (stale()) return;
      final status = e is BackendException ? e.statusCode : null;
      final message = e is BackendException ? e.message : e.toString();
      if (!requesting && status != 401 && status != 403 && status != 429) {
        runtime.syncError = message;
      } else {
        runtime.pollFailures++;
        final transient =
            e is TimeoutException ||
            (e is BackendException &&
                e.retryable != false &&
                (status == null || status == 408 || status >= 500));
        if (source == ChatDeliverySource.live &&
            runtime.mobileActive &&
            transient &&
            runtime.pollFailures == 1) {
          return;
        }
        runtime.mobileActive = false;
        runtime.mobileError = message;
      }
      callbacks.notifyListeners();
    } finally {
      if (runtime.session.isCurrent(generation) &&
          epoch == runtime.receiveEpoch) {
        runtime.pollingMobile = false;
      }
    }
  }

  int internalStaticBubbleCount(List<MobilePollMessage> messages) {
    var count = 0;
    for (final message in messages) {
      if (message.content.trim().isNotEmpty) {
        count += message.behaviorKind.isNotEmpty
            ? 1
            : callbacks.internalSplitSegments(message.content).length;
      }
      if (message.sticker != null && runtime.stickerEnabled()) count++;
    }
    return count;
  }

  bool internalContainsStaleDelivery(List<MobilePollMessage> messages) {
    final now = DateTime.now();
    return messages.any((message) {
      final timestamp = message.timestamp;
      return timestamp != null &&
          now.difference(timestamp) >= ChatRuntimeState.staleDeliveryThreshold;
    });
  }

  void internalAppendMobileMessages(
    List<MobilePollMessage> messages, {
    required bool animate,
  }) {
    if (!animate) {
      final immediate = <ChatMessage>[];
      for (final message in messages) {
        final base = message.toChatMessage();
        if (message.content.trim().isNotEmpty) {
          final parts = message.behaviorKind.isNotEmpty
              ? [message.content]
              : callbacks.internalSplitSegments(message.content);
          final displayParts = inlineDisplayParts(
            message.content,
            message.displayText,
            parts,
          );
          immediate.addAll(
            parts.asMap().entries.map(
              (entry) => ChatMessage(
                role: 'him',
                text: entry.value,
                displayText: displayParts[entry.key],
                time: base.time,
                dateKey: callbacks.internalDateKey(base.timestamp),
                turnId: message.id.trim().isEmpty ? null : message.id.trim(),
                retainOnRefresh: true,
              ),
            ),
          );
        }
        if (message.sticker != null && runtime.stickerEnabled()) {
          immediate.add(
            ChatMessage(
              role: 'him',
              text: '',
              time: base.time,
              dateKey: callbacks.internalDateKey(base.timestamp),
              sticker: message.sticker,
              retainOnRefresh: true,
            ),
          );
        }
        if (message.artifacts.isNotEmpty) {
          immediate.add(
            ChatMessage(
              role: 'him',
              text: '',
              time: base.time,
              dateKey: callbacks.internalDateKey(base.timestamp),
              turnId: message.id.trim().isEmpty ? null : message.id.trim(),
              artifacts: message.artifacts,
              retainOnRefresh: true,
            ),
          );
        }
      }
      if (immediate.isNotEmpty) {
        final fresh = callbacks.internalMergeIncomingRows(immediate);
        runtime.sent.addAll(fresh);
        if (fresh.isNotEmpty) callbacks.internalFollowIncoming(fresh.length);
      }
      return;
    }
    for (final message in messages) {
      final base = message.toChatMessage();
      if (message.content.trim().isNotEmpty) {
        final parts = message.behaviorKind.isNotEmpty
            ? [message.content]
            : callbacks.internalSplitSegments(message.content);
        unawaited(
          callbacks.internalAppendSegments(
            parts,
            time: base.time,
            displayParts: inlineDisplayParts(
              message.content,
              message.displayText,
              parts,
            ),
            turnId: message.id.trim().isEmpty ? null : message.id.trim(),
            timestamp: message.timestamp,
          ),
        );
      }
      if (message.sticker != null && runtime.stickerEnabled()) {
        unawaited(
          callbacks.internalAppendSticker(message.sticker!, time: base.time),
        );
      }
      if (message.artifacts.isNotEmpty) {
        unawaited(
          callbacks.internalAppendArtifacts(
            message.artifacts,
            time: base.time,
            turnId: message.id.trim().isEmpty ? null : message.id.trim(),
          ),
        );
      }
      if (message.voiceAvailable &&
          runtime.autoPlayVoice() &&
          message.content.trim().isNotEmpty) {
        unawaited(callbacks.internalSynthesizeAndPlay(message.content));
      }
    }
  }

  bool internalStaleDelivery(int generation, String? origin, String? owner) {
    return runtime.session.isStale(generation) ||
        origin != runtime.deliveryOrigin()?.trim() ||
        owner != runtime.deliveryOwner()?.trim();
  }

  void internalSyncDeliveryScope(String? origin, String? owner) {
    final changed =
        runtime.boundDeliveryOrigin != origin ||
        runtime.boundDeliveryOwner != owner;
    if (!changed) return;
    if (runtime.boundDeliveryOrigin != null ||
        runtime.boundDeliveryOwner != null) {
      runtime.lastAckedMobileSeq = null;
      runtime.seenIds.clear();
    }
    runtime.boundDeliveryOrigin = origin;
    runtime.boundDeliveryOwner = owner;
  }

  Future<void> internalBindDeliveryScope() async {
    final origin = runtime.deliveryOrigin()?.trim();
    final owner = runtime.deliveryOwner()?.trim();
    if (origin == null || origin.isEmpty || owner == null || owner.isEmpty) {
      return;
    }
    await runtime.settings.bindMobileDeliveryScope(
      origin: origin,
      owner: owner,
    );
  }

  bool internalShouldReplayPending(PendingMobileEnvelope envelope) {
    if (!envelope.replayable) return false;
    final text = envelope.content.trim();
    if (text.isEmpty &&
        envelope.artifacts.isEmpty &&
        envelope.sticker == null) {
      return false;
    }
    final identity = envelope.identity;
    if (identity == null) return false;
    // Native `seen` means notification delivery, not Flutter presentation.
    // The pending envelope is precisely the handoff of that already-seen item.
    if (envelope.artifacts.isEmpty &&
        envelope.sticker == null &&
        (runtime.syncReplyIds.contains(identity) ||
            callbacks.internalHistoryContainsIdentity(
              identity,
              content: text,
            ))) {
      return false;
    }
    if (envelope.artifacts.isEmpty &&
        envelope.sticker == null &&
        callbacks.internalIsRecentReply(text, msgId: identity)) {
      return false;
    }
    callbacks.internalRememberReply(text, msgId: identity);
    return true;
  }

  List<ChatMessage> internalPendingRows(PendingMobileEnvelope envelope) {
    final base = envelope.toChatMessage();
    final parts = envelope.content.trim().isEmpty
        ? <String>[]
        : callbacks.internalSplitSegments(envelope.content);
    final displays = inlineDisplayParts(
      envelope.content,
      envelope.displayText,
      parts,
    );
    return [
      for (var i = 0; i < parts.length; i++)
        ChatMessage(
          role: 'him',
          text: parts[i],
          displayText: displays[i],
          time: base.time,
          timestamp: base.timestamp,
          dateKey: base.dateKey,
          turnId: envelope.identity,
          retainOnRefresh: true,
        ),
      if (envelope.toArtifactMessage() case final artifact?) artifact,
      if (envelope.sticker != null && runtime.stickerEnabled())
        ChatMessage(
          role: 'him',
          text: '',
          sticker: envelope.sticker,
          turnId: envelope.identity,
          time: base.time,
          timestamp: base.timestamp,
          dateKey: base.dateKey,
          retainOnRefresh: true,
        ),
    ];
  }
}
