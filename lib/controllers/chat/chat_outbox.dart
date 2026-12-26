import 'dart:async';
import 'dart:convert';

import '../../models/app_models.dart';
import '../../models/screen_context.dart';
import '../../models/session_scope.dart';
import '../../services/backend_client.dart';
import '../../services/mobile_outbox_store.dart';

import 'chat_runtime_state.dart';

class ChatOutboxCallbacks {
  ChatOutboxCallbacks({
    required this.notifyListeners,
    required this.clearReplyTarget,
    required this.internalCaptureScope,
    required this.internalScopeStillLive,
    required this.refreshConnection,
    required this.internalExecuteOutgoing,
  });
  final void Function() notifyListeners;
  final void Function() clearReplyTarget;
  final SessionScope Function(int generation) internalCaptureScope;
  final bool Function(int generation, SessionScope scope)
  internalScopeStillLive;
  final Future<void> Function() refreshConnection;
  final Future<void> Function(OutboxEntry row, SessionScope scope)
  internalExecuteOutgoing;
}

class ChatOutbox {
  ChatOutbox(this.runtime, this.callbacks);
  final ChatRuntimeState runtime;
  final ChatOutboxCallbacks callbacks;

  Future<void> stopGeneration() async {
    if (runtime.controlBusy) return;
    runtime.controlBusy = true;
    callbacks.notifyListeners();
    try {
      final active = List<Map<String, dynamic>>.of(
        runtime.conversationControl.executions,
      );
      final target = runtime.conversationControl.stopTarget;
      final known = active.map((row) => row['request_id']).toSet();
      final local = runtime.outboxStates.keys
          .where(
            (id) =>
                runtime.outboxStates[id] == OutboxState.sending &&
                !known.contains(id),
          )
          .lastOrNull;
      if (local != null && (target == null || target['background'] == true)) {
        await runtime.conversationControl.action('stop_request', local);
      } else if (target != null) {
        await runtime.conversationControl.action(
          'stop',
          target['execution_id'] as String,
        );
      }
    } finally {
      runtime.controlBusy = false;
      if (!runtime.session.disposed) callbacks.notifyListeners();
    }
  }

  Future<void> deleteRound(ChatMessage message) async {
    final id = message.turnId;
    if (id == null || runtime.controlBusy) return;
    runtime.controlBusy = true;
    callbacks.notifyListeners();
    try {
      final operation = runtime.conversationControl.operations.putIfAbsent(
        id,
        mintRequestId,
      );
      await runtime.conversationControl.action(
        'delete',
        id,
        body: {'operation_id': operation},
      );
      if (runtime.replyTarget?.turnId == id) {
        runtime.replyTarget = null;
        runtime.replyQuote = null;
      }
    } finally {
      runtime.controlBusy = false;
      if (!runtime.session.disposed) callbacks.notifyListeners();
    }
  }

  void internalObserveReplyApply(String? requestId) {
    final clock = runtime.replyClocks.remove(requestId);
    final access = runtime.accessToken;
    if (clock == null || access == null) return;
    unawaited(
      runtime
          .backend()
          .reportMobileRealtimeMetric(
            'reply_apply_ms',
            clock.elapsedMilliseconds.clamp(0, 600000),
            token: access,
          )
          .catchError((Object _) {}),
    );
  }

  OutboxState? deliveryState(ChatMessage message) =>
      runtime.outboxStates[message.requestId];

  ChatMessage? messageForOutgoing(String requestId) {
    final visible = runtime.history
        .followedBy(runtime.sent)
        .where((m) => m.role == 'you' && m.requestId == requestId)
        .firstOrNull;
    if (visible != null) return visible;
    final row = runtime.outboxRows[requestId];
    return row == null ? null : internalOutgoingMessage(row);
  }

  void internalEndLocalWait({String? requestId, bool uncertain = false}) {
    final active = runtime.localWaitRequest;
    if (active == null || (requestId != null && requestId != active)) return;
    runtime.localWaitTimer?.cancel();
    runtime.localWaitTimer = null;
    runtime.localWaitRequest = null;
    if (uncertain) {
      for (final list in [runtime.sent, runtime.history]) {
        for (var i = 0; i < list.length; i++) {
          final message = list[i];
          if (message.role == 'you' && message.requestId == active) {
            list[i] = message.copyWith(uncertainSince: runtime.clock());
          }
        }
      }
    }
  }

  void internalBeginLocalWait(String requestId, int generation) {
    internalEndLocalWait();
    runtime.localWaitRequest = requestId;
    runtime.localWaitTimer = Timer(runtime.localWaitTimeout, () {
      if (!runtime.session.isCurrent(generation) ||
          runtime.localWaitRequest != requestId) {
        return;
      }
      internalEndLocalWait(requestId: requestId, uncertain: true);
      callbacks.notifyListeners();
    });
  }

  Future<bool> send(String text, {ReplyTarget? replyToOverride}) async {
    final value = text.trim();
    final token = runtime.accessToken;
    if (value.isEmpty || token == null) return false;
    final target = runtime.replyTarget;
    final replyTo =
        replyToOverride ??
        (runtime.replyTarget == null
            ? null
            : (runtime.replyQuote ??
                  ReplyTarget.fromMessage(
                    runtime.replyTarget!,
                    messages: [...runtime.history, ...runtime.sent],
                  )));
    final saved = await internalEnqueueOutgoing(
      value,
      replyTo: replyTo,
      voiceReceipt: runtime.backend().takeVoiceReceipt(
        value,
        scope: runtime.voiceScope?.call(),
      ),
    );
    if (saved &&
        !runtime.session.disposed &&
        replyToOverride == null &&
        identical(runtime.replyTarget, target)) {
      callbacks.clearReplyTarget();
    }
    return saved;
  }

  Future<void> internalRetryOutgoing(String requestId) async {
    if (runtime.acceptedRequestIds.contains(requestId)) return;
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    try {
      final rows = await runtime.outbox.readScope(internalOutboxScope(scope));
      if (!callbacks.internalScopeStillLive(scope.generation, scope)) return;
      final row = rows.where((row) => row.requestId == requestId).firstOrNull;
      if (row == null || runtime.acceptedRequestIds.contains(requestId)) return;
      if (row.state == OutboxState.outcomeUnknown ||
          row.state == OutboxState.sending) {
        await callbacks.refreshConnection();
        return;
      }
      if (!row.locallyStopped &&
          row.state != OutboxState.retryableFailed &&
          !(row.state == OutboxState.blocked &&
              (row.statusCode == 401 || row.statusCode == 403))) {
        return;
      }
      final queuedAt = runtime.clock();
      if (await runtime.outbox.setState(
            row,
            OutboxState.queued,
            queuedAt: queuedAt,
          ) &&
          callbacks.internalScopeStillLive(scope.generation, scope)) {
        internalRenderOutgoing(
          row.withState(OutboxState.queued, queuedAt: queuedAt),
        );
        callbacks.notifyListeners();
        internalRequestOutboxDrain();
      }
    } catch (_) {
      internalReportOutboxError(scope);
    }
  }

  bool isWithdrawn(ChatMessage message) {
    final control = runtime.conversationControl;
    if (control.hidden.contains(message.turnId) ||
        control.hiddenRequests.contains(message.requestId)) {
      return true;
    }
    if (!message.unanswered) return false;
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    return runtime.outbox.hiddenOnDevice(internalOutboxScope(scope), message);
  }

  Future<void> hideUnanswered(ChatMessage message) async {
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    if (deliveryState(message) != null || !message.unanswered) return;
    await runtime.outbox.hideUnanswered(internalOutboxScope(scope), message);
    if (callbacks.internalScopeStillLive(scope.generation, scope)) {
      if (runtime.replyTarget?.id == message.id) callbacks.clearReplyTarget();
      callbacks.notifyListeners();
    }
  }

  Future<void> removeFromOutbox(ChatMessage message) async {
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    try {
      final rows = await runtime.outbox.readScope(internalOutboxScope(scope));
      if (!callbacks.internalScopeStillLive(scope.generation, scope)) return;
      final row = rows
          .where((row) => row.requestId == message.requestId)
          .firstOrNull;
      if (row == null || row.state == OutboxState.sending) return;
      if (!await runtime.outbox.setState(
            row,
            null,
            requireCurrent: true,
            hideEcho: true,
          ) ||
          !callbacks.internalScopeStillLive(scope.generation, scope)) {
        return;
      }
      runtime.preDispatchStops[row.requestId]?.completeError(
        StateError('outbox_stopped'),
      );
      runtime.outboxStates.remove(row.requestId);
      runtime.outboxRows.remove(row.requestId);
      runtime.restoredUnknownRequestIds.remove(row.requestId);
      if (runtime.replyTarget?.requestId == row.requestId) {
        callbacks.clearReplyTarget();
      }
      internalScheduleQueueExpiry();
      for (final list in [runtime.sent, runtime.history]) {
        list.removeWhere(
          (item) =>
              item.role == 'you' &&
              item.turnId == null &&
              item.requestId == row.requestId,
        );
      }
      callbacks.notifyListeners();
      internalRequestOutboxDrain();
    } catch (_) {
      internalReportOutboxError(scope);
    }
  }

  /// Explicit user decision; retain the request for later receipt reconciliation.
  Future<void> skipOutgoing(ChatMessage message) async {
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    final row = runtime.outboxRows[message.requestId];
    if (row == null || row.state == OutboxState.sending) return;
    try {
      if (await runtime.outbox.setState(row, OutboxState.skipped) &&
          callbacks.internalScopeStillLive(scope.generation, scope)) {
        runtime.preDispatchStops[row.requestId]?.completeError(
          StateError('outbox_stopped'),
        );
        final skipped = row.withState(OutboxState.skipped);
        if (runtime.restoredUnknownRequestIds.contains(row.requestId)) {
          runtime.outboxRows[row.requestId] = skipped;
          runtime.outboxStates[row.requestId] = skipped.state;
        } else {
          internalRenderOutgoing(skipped);
        }
        callbacks.notifyListeners();
        internalRequestOutboxDrain();
      }
    } catch (_) {
      internalReportOutboxError(scope);
    }
  }

  String internalOutboxScope(SessionScope scope) => jsonEncode([
    scope.origin,
    scope.owner,
    scope.charId,
    'reality',
    'mobile',
  ]);

  void internalReportOutboxError(SessionScope scope) {
    if (!callbacks.internalScopeStillLive(scope.generation, scope)) return;
    runtime.outboxError = 'storage';
    callbacks.notifyListeners();
  }

  Future<bool> internalEnqueueOutgoing(
    String text, {
    ReplyTarget? replyTo,
    List<PickedUploadFile> files = const [],
    String caption = '',
    String? voiceReceipt,
  }) {
    // Coalesce only callbacks for the same in-flight durable UI event. Once
    // committed, deliberately sending the same content again remains possible.
    final key = jsonEncode([
      internalOutboxScope(
        callbacks.internalCaptureScope(runtime.session.generation),
      ),
      text,
      replyTo?.toJson(),
      caption,
      voiceReceipt,
      for (final file in files) [file.name, base64Encode(file.bytes)],
    ]);
    return runtime.enqueueEvents.putIfAbsent(key, () {
      return internalPersistOutgoing(
        text,
        replyTo: replyTo,
        files: files,
        caption: caption,
        voiceReceipt: voiceReceipt,
      ).whenComplete(() {
        runtime.enqueueEvents.remove(key);
      });
    });
  }

  Future<bool> internalPersistOutgoing(
    String text, {
    ReplyTarget? replyTo,
    List<PickedUploadFile> files = const [],
    String caption = '',
    String? voiceReceipt,
  }) async {
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    final requestId = mintRequestId();
    final createdAt = runtime.clock();
    if (files.isEmpty) {
      // Give text immediate local feedback. Only the durable row below can
      // enter the network drain, and it reuses this bubble by request ID.
      runtime.sent.add(
        ChatMessage(
          role: 'you',
          text: text,
          time: '现在',
          timestamp: createdAt,
          retainOnRefresh: true,
          requestId: requestId,
          quotedText: replyTo?.focusText ?? replyTo?.text,
          quotedLabel: replyTo == null ? null : 'reply',
          retryReplyTo: replyTo,
        ),
      );
      runtime.scrollController.follow();
      callbacks.notifyListeners();
    }
    try {
      final row = await runtime.outbox.enqueue(
        (sequence) => OutboxEntry(
          requestId: requestId,
          scope: internalOutboxScope(scope),
          sequence: sequence,
          createdAt: createdAt,
          text: text,
          replyTo: replyTo,
          files: files,
          caption: caption,
          voiceReceipt: voiceReceipt,
        ),
      );
      if (!callbacks.internalScopeStillLive(scope.generation, scope)) {
        return true;
      }
      runtime.outboxError = null;
      runtime.scrollController.follow();
      runtime.showJumpToLatest = false;
      runtime.unreadHimCount = 0;
      internalRenderOutgoing(row);
      if (runtime.localWaitRequest == null) {
        internalBeginLocalWait(row.requestId, scope.generation);
      }
      callbacks.notifyListeners();
      runtime.scrollController.followAfterLayout();
      internalRequestOutboxDrain();
      return true;
    } catch (_) {
      if (!runtime.outboxRows.containsKey(requestId)) {
        for (final store in [runtime.sent, runtime.history]) {
          store.removeWhere((m) => m.requestId == requestId);
        }
      }
      internalReportOutboxError(scope);
      return false;
    }
  }

  bool canCancelMessage(ChatMessage message) =>
      deliveryState(message) == OutboxState.queued;

  Future<void> cancelQueuedMessage(ChatMessage message) async {
    final row = runtime.outboxRows[message.requestId];
    if (row == null || row.state != OutboxState.queued) return;
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    try {
      await internalStopQueued(row, OutboxState.cancelled, scope);
    } catch (_) {
      internalReportOutboxError(scope);
    }
  }

  Future<void> internalStopQueued(
    OutboxEntry row,
    OutboxState state,
    SessionScope scope,
  ) async {
    if (!callbacks.internalScopeStillLive(scope.generation, scope)) return;
    if (await runtime.outbox.setState(row, state)) {
      runtime.preDispatchStops[row.requestId]?.completeError(
        StateError('outbox_stopped'),
      );
      if (callbacks.internalScopeStillLive(scope.generation, scope)) {
        internalRenderOutgoing(row.withState(state));
        if (runtime.localWaitRequest == row.requestId) {
          internalEndLocalWait(requestId: row.requestId);
          internalBeginNextQueuedWait(scope);
        }
        callbacks.notifyListeners();
        internalRequestOutboxDrain();
      }
    }
  }

  void internalBeginNextQueuedWait(SessionScope scope) {
    final next = runtime.outboxRows.values
        .where(
          (row) =>
              row.scope == internalOutboxScope(scope) &&
              row.state == OutboxState.queued &&
              !internalQueueExpired(row),
        )
        .firstOrNull;
    if (next != null) internalBeginLocalWait(next.requestId, scope.generation);
  }

  bool internalQueueExpired(OutboxEntry row) =>
      !runtime.clock().isBefore(row.queuedAt.add(runtime.queueWaitTimeout));

  void internalScheduleQueueExpiry({bool afterError = false}) {
    runtime.queueExpiryTimer?.cancel();
    if (runtime.session.disposed) return;
    final scope = callbacks.internalCaptureScope(runtime.session.generation);
    final rows =
        runtime.outboxRows.values
            .where(
              (row) =>
                  row.scope == internalOutboxScope(scope) &&
                  row.state == OutboxState.queued,
            )
            .toList()
          ..sort((a, b) => a.queuedAt.compareTo(b.queuedAt));
    if (rows.isEmpty) return;
    final delay = rows.first.queuedAt
        .add(runtime.queueWaitTimeout)
        .difference(runtime.clock());
    runtime.queueExpiryTimer = Timer(
      afterError
          ? const Duration(seconds: 5)
          : (delay.isNegative ? Duration.zero : delay),
      () async {
        var failed = false;
        try {
          for (final row in rows) {
            if (internalQueueExpired(row)) {
              await internalStopQueued(row, OutboxState.expired, scope);
            }
          }
        } catch (_) {
          failed = true;
          if (!runtime.session.disposed) internalReportOutboxError(scope);
        } finally {
          internalScheduleQueueExpiry(afterError: failed);
        }
      },
    );
  }

  Future<void> internalRestoreOutbox(int generation) async {
    final scope = callbacks.internalCaptureScope(generation);
    try {
      final rows = await runtime.outbox.readScope(internalOutboxScope(scope));
      if (!callbacks.internalScopeStillLive(generation, scope)) return;
      for (var row in rows) {
        if (row.state == OutboxState.queued && internalQueueExpired(row)) {
          if (await runtime.outbox.setState(row, OutboxState.expired)) {
            row = row.withState(OutboxState.expired);
          }
        }
        if (!callbacks.internalScopeStillLive(generation, scope)) return;
        if (runtime.acceptedRequestIds.contains(row.requestId)) continue;
        final restoredUnknown =
            (row.state == OutboxState.outcomeUnknown ||
                (row.state == OutboxState.sending && !runtime.sending)) &&
            (runtime.restoredUnknownRequestIds.contains(row.requestId) ||
                !runtime.history
                    .followedBy(runtime.sent)
                    .any(
                      (m) => m.role == 'you' && m.requestId == row.requestId,
                    ));
        if (restoredUnknown) {
          runtime.restoredUnknownRequestIds.add(row.requestId);
        }
        if (row.hiddenOnRestore || restoredUnknown) {
          if (!callbacks.internalScopeStillLive(generation, scope)) return;
          // Retain the terminal identity for receipt reconciliation,
          // but never resurrect retired local bubbles on refresh or restart.
          runtime.outboxRows[row.requestId] = row;
          runtime.outboxStates[row.requestId] = row.state;
          for (final list in [runtime.sent, runtime.history]) {
            list.removeWhere(
              (m) =>
                  m.requestId == row.requestId &&
                  (m.role == 'you' || m.role == 'reasoning'),
            );
          }
          internalEndLocalWait(requestId: row.requestId);
          continue;
        }
        internalRenderOutgoing(
          row.state == OutboxState.sending && !runtime.sending
              ? row.withState(OutboxState.outcomeUnknown)
              : row,
        );
      }
      if (runtime.outbox.corruptEntries > 0) runtime.outboxError = 'corrupt';
      callbacks.notifyListeners();
    } catch (_) {
      internalReportOutboxError(scope);
    }
  }

  ChatMessage internalRenderOutgoing(OutboxEntry row) {
    runtime.restoredUnknownRequestIds.remove(row.requestId);
    runtime.outboxStates[row.requestId] = row.state;
    runtime.outboxRows[row.requestId] = row;
    internalScheduleQueueExpiry();
    final uncertain = row.state == OutboxState.outcomeUnknown;
    final failed =
        row.state == OutboxState.blocked ||
        row.state == OutboxState.retryableFailed ||
        row.locallyStopped;
    for (final list in [runtime.sent, runtime.history]) {
      final i = list.indexWhere(
        (message) =>
            message.role == 'you' && message.requestId == row.requestId,
      );
      if (i >= 0) {
        return list[i] = list[i].copyWith(
          failed: failed,
          uncertainSince: uncertain ? row.createdAt : null,
          clearUncertain: !uncertain,
        );
      }
    }
    final message = internalOutgoingMessage(row);
    runtime.sent.add(message);
    return message;
  }

  ChatMessage internalOutgoingMessage(OutboxEntry row) => ChatMessage(
    id: -row.sequence,
    role: 'you',
    text: row.text,
    time: '现在',
    timestamp: row.createdAt,
    retainOnRefresh: true,
    requestId: row.requestId,
    quotedText: row.replyTo?.focusText ?? row.replyTo?.text,
    quotedLabel: row.replyTo == null ? null : 'reply',
    retryReplyTo: row.replyTo,
    attachments: row.files,
    uploadNote: row.caption,
    failed: row.hiddenOnRestore && row.state != OutboxState.skipped,
    uncertainSince: row.state == OutboxState.outcomeUnknown
        ? row.createdAt
        : null,
  );

  void internalRequestOutboxDrain() {
    if (runtime.session.disposed || runtime.accessToken == null) return;
    // Sending resolves its own live grant. History, activation and inbound
    // long polls must not delay an already persisted outgoing message.
    runtime.drainRequested = true;
    if (runtime.drainGeneration != null) return;
    unawaited(
      internalDrainOutbox(
        callbacks.internalCaptureScope(runtime.session.generation),
      ),
    );
  }

  Future<void> internalDrainOutbox(SessionScope scope) async {
    final generation = scope.generation;
    runtime.drainGeneration = generation;
    try {
      do {
        runtime.drainRequested = false;
        while (callbacks.internalScopeStillLive(generation, scope) &&
            runtime.accessToken != null) {
          final rows = await runtime.outbox.readScope(
            internalOutboxScope(scope),
          );
          if (!callbacks.internalScopeStillLive(generation, scope) ||
              rows.isEmpty) {
            break;
          }
          // Unresolved attempts retain their identity for reconciliation, but
          // must not hold unrelated, later input hostage. Never replay them.
          final row = rows
              .where((row) => row.state == OutboxState.queued)
              .firstOrNull;
          if (row == null) break;
          await callbacks.internalExecuteOutgoing(row, scope);
        }
      } while (runtime.drainRequested &&
          callbacks.internalScopeStillLive(generation, scope));
    } catch (_) {
      internalReportOutboxError(scope);
    } finally {
      runtime.drainGeneration = null;
      if (runtime.drainRequested) internalRequestOutboxDrain();
    }
  }
}
