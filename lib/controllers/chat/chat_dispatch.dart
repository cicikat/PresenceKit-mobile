import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/app_models.dart';
import '../../models/chat_artifact.dart';
import '../../models/session_scope.dart';
import '../../services/backend_client.dart';
import '../../services/mobile_outbox_store.dart';

import 'chat_runtime_state.dart';

/// Decide the Outbox state for a failed dispatch (E0-05).
///
/// Structured contract fields win when present: an explicit
/// `outcome_unknown` execution state is never auto-replayed; `not_started`
/// (or a confirmed `failed` the backend marks retryable) is safe to retry;
/// a confirmed non-retryable failure is blocked. Without structured info
/// the legacy heuristic applies: permanent 4xx -> blocked, not dispatched
/// or session_not_found -> retryableFailed, otherwise outcomeUnknown.
OutboxState outboxStateForDispatchError(
  Object error, {
  required bool dispatched,
}) {
  final exception = error is BackendException ? error : null;
  final status = exception?.statusCode;
  if (exception?.executionState == 'outcome_unknown') {
    return OutboxState.outcomeUnknown;
  }
  if (exception?.isSessionNotFound ?? false) {
    return OutboxState.retryableFailed;
  }
  switch (exception?.executionState) {
    case 'not_started':
      return OutboxState.retryableFailed;
    case 'failed':
      return exception!.retryable == true
          ? OutboxState.retryableFailed
          : OutboxState.blocked;
  }
  if (status == 401 || status == 403 || status == 413 || status == 422) {
    return OutboxState.blocked;
  }
  if (!dispatched) {
    return OutboxState.retryableFailed;
  }
  return OutboxState.outcomeUnknown;
}

class ChatDispatchCallbacks {
  ChatDispatchCallbacks({
    required this.loadHistory,
    required this.notifyListeners,
    required this.internalBindUserTurn,
    required this.internalSettleSend,
    required this.internalShouldAppendSynchronousReply,
    required this.internalAppendReply,
    required this.internalAppendArtifacts,
    required this.internalQueueExpired,
    required this.internalStopQueued,
    required this.internalRenderOutgoing,
    required this.internalNowLabel,
    required this.internalBeginLocalWait,
    required this.internalWithLiveGrant,
    required this.internalScopeStillLive,
    required this.internalCaptureScope,
    required this.internalOutboxScope,
    required this.internalEndLocalWait,
    required this.internalBeginNextQueuedWait,
    required this.internalFlushHistoryRefresh,
    required this.internalReportOutboxError,
    required this.internalRequestOutboxDrain,
  });
  final Future<void> Function({bool reconcileLocal, bool backgroundRefresh})
  loadHistory;
  final void Function() notifyListeners;
  final void Function(int id, String? turnId) internalBindUserTurn;
  final bool Function({int? userId, String? requestId}) internalSettleSend;
  final bool Function(BackendChatResponse response)
  internalShouldAppendSynchronousReply;
  final Future<void> Function(
    String reply, {
    String? displayText,
    String? turnId,
  })
  internalAppendReply;
  final Future<void> Function(
    List<ChatArtifact> artifacts, {
    String? time,
    String? turnId,
  })
  internalAppendArtifacts;
  final bool Function(OutboxEntry row) internalQueueExpired;
  final Future<void> Function(
    OutboxEntry row,
    OutboxState state,
    SessionScope scope,
  )
  internalStopQueued;
  final ChatMessage Function(OutboxEntry row) internalRenderOutgoing;
  final String Function() internalNowLabel;
  final void Function(String requestId, int generation) internalBeginLocalWait;
  final Future<T> Function<T>({
    required SessionScope scope,
    required int generation,
    required Future<T> Function(PresenceSessionGrant grant) call,
  })
  internalWithLiveGrant;
  final bool Function(int generation, SessionScope scope)
  internalScopeStillLive;
  final SessionScope Function(int generation) internalCaptureScope;
  final String Function(SessionScope scope) internalOutboxScope;
  final void Function({String? requestId, bool uncertain}) internalEndLocalWait;
  final void Function(SessionScope scope) internalBeginNextQueuedWait;
  final void Function() internalFlushHistoryRefresh;
  final void Function(SessionScope scope) internalReportOutboxError;
  final void Function() internalRequestOutboxDrain;
}

class ChatDispatch {
  ChatDispatch(this.runtime, this.callbacks);
  final ChatRuntimeState runtime;
  final ChatDispatchCallbacks callbacks;

  Future<void> internalApplyChatResponse({
    required BackendChatResponse response,
    required int userId,
    required ChatMessage anchor,
  }) async {
    if (response.state == 'stopped' || response.state == 'interrupted') {
      runtime.himTyping = false;
      runtime.sent.removeWhere((row) => row.id == anchor.id);
      for (final store in [runtime.sent, runtime.history]) {
        final index = store.indexWhere(
          (m) => m.id == userId && m.role == 'you',
        );
        if (index < 0 || store[index].turnId != null) continue;
        store[index] = store[index].copyWith(
          turnId: response.turnId,
          unanswered: response.turnId == null,
        );
      }
      callbacks.notifyListeners();
      await callbacks.loadHistory(
        reconcileLocal: true,
        backgroundRefresh: true,
      );
      return;
    }
    if (response.turnId != null &&
        runtime.conversationControl.hidden.contains(response.turnId)) {
      runtime.sent.removeWhere(
        (row) => row.id == userId || row.id == anchor.id,
      );
      callbacks.notifyListeners();
      return;
    }

    if (response.criticalWritten == false) {
      throw const BackendException(
        'execution_outcome_unknown',
        statusCode: 503,
      );
    }
    callbacks.internalBindUserTurn(userId, response.turnId);
    final anchorIndex = runtime.sent.indexWhere((m) => m.id == anchor.id);
    final restoredAnchor =
        response.turnId != null &&
        runtime.history.any(
          (m) =>
              m.role == 'reasoning' &&
              (m.turnId == response.turnId || m.text == response.turnId),
        );
    if (anchorIndex >= 0 && restoredAnchor) {
      runtime.sent.removeAt(anchorIndex);
    } else if (anchorIndex >= 0) {
      runtime.sent[anchorIndex] = ChatMessage(
        id: anchor.id,
        role: 'reasoning',
        text: response.turnId ?? '',
        time: anchor.time,
        // A missing turn_id is not a send failure: the server accepted it.
        turnId: response.turnId,
      );
    }
    callbacks.internalSettleSend(userId: userId);
    callbacks.notifyListeners();
    runtime.lastBackendReply = response.withoutDeliveryReceipt();
    if (callbacks.internalShouldAppendSynchronousReply(response)) {
      unawaited(internalPresentReply(response));
    }
  }

  /// Queue text and artifacts in order, then let reveal timers run separately
  /// from the durable sending slot. A display failure cannot replay a send.
  Future<void> internalPresentReply(BackendChatResponse response) async {
    try {
      await Future.wait<void>([
        callbacks.internalAppendReply(
          response.reply,
          displayText: response.displayText,
          turnId: response.turnId,
        ),
        callbacks.internalAppendArtifacts(
          response.artifacts,
          turnId: response.turnId,
        ),
      ]);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'chat reply presentation',
        ),
      );
    }
  }

  final _active = <String, int>{};

  Future<void> internalExecuteOutgoing(
    OutboxEntry row,
    SessionScope scope,
  ) {
    final admitted = Completer<void>();
    final attempt = _sendAndReconcile(row, scope, admitted);
    return Future.any<void>([attempt, admitted.future]);
  }

  Future<void> _sendAndReconcile(
    OutboxEntry row,
    SessionScope scope,
    Completer<void> admitted,
  ) async {
    final generation = scope.generation;
    final token = runtime.accessToken;
    if (token == null) return;
    if (callbacks.internalQueueExpired(row)) {
      await callbacks.internalStopQueued(row, OutboxState.expired, scope);
      return;
    }
    final stop = Completer<BackendChatResponse>();
    final acceptedTask = Completer<BackendChatResponse?>();
    runtime.preDispatchStops[row.requestId] = stop;
    final user = callbacks.internalRenderOutgoing(row);
    final anchor = ChatMessage(
      role: 'reasoning',
      text: '',
      time: callbacks.internalNowLabel(),
      requestId: row.requestId,
    );
    runtime.sent.add(anchor);
    _active[row.requestId] = generation;
    runtime.sending = true;
    if (!runtime.session.playingSegments) runtime.himTyping = false;
    callbacks.internalBeginLocalWait(row.requestId, generation);
    runtime.backendError = null;
    runtime.replyClocks[row.requestId] = Stopwatch()..start();
    while (runtime.replyClocks.length > 200) {
      runtime.replyClocks.remove(runtime.replyClocks.keys.first);
    }
    callbacks.notifyListeners();

    ({BackendClient backend, VoiceInputScope scope})? receiptContext;
    var dispatched = false;
    var confirmed = false;
    var expired = false;
    try {
      final pending = callbacks.internalWithLiveGrant(
        scope: scope,
        generation: generation,
        call: (grant) async {
          if (expired ||
              grant.ownerId != scope.owner ||
              grant.charId != scope.charId ||
              grant.domain != 'reality' ||
              token != runtime.accessToken) {
            throw const BackendException('session_scope_stale');
          }
          if (!dispatched) {
            if (callbacks.internalQueueExpired(row)) {
              await callbacks.internalStopQueued(
                row,
                OutboxState.expired,
                scope,
              );
              throw StateError('outbox_stopped');
            }
            if (!await runtime.outbox.setState(row, OutboxState.sending)) {
              throw StateError('outbox_stopped');
            }
            row = row.withState(OutboxState.sending);
            if (expired ||
                !callbacks.internalScopeStillLive(generation, scope)) {
              await runtime.outbox.setState(row, OutboxState.retryableFailed);
              throw StateError('outbox_stopped');
            }
            callbacks.internalRenderOutgoing(row);
            callbacks.notifyListeners();
          }
          runtime.preDispatchStops.remove(row.requestId);
          dispatched = true;
          runtime.taskAcceptances[row.requestId] = acceptedTask;
          runtime.conversationControl.watchAdmission(row.requestId, admitted);
          runtime.tasks.schedule();
          final backend = runtime.backend();
          final snapshot = runtime.voiceScope?.call();
          if (snapshot != null &&
              snapshot.grant.sessionId == grant.sessionId &&
              snapshot.grant.ownerId == grant.ownerId &&
              snapshot.grant.charId == grant.charId &&
              snapshot.grant.domain == grant.domain) {
            receiptContext = (backend: backend, scope: snapshot);
          }
          return row.files.isEmpty
              ? backend.sendChat(
                  row.text,
                  token: token,
                  replyTo: row.replyTo,
                  requestId: row.requestId,
                  sessionId: grant.sessionId,
                  voiceReceipt: row.voiceReceipt,
                )
              : backend.uploadFiles(
                  files: row.files,
                  token: token,
                  message: row.caption,
                  requestId: row.requestId,
                  sessionId: grant.sessionId,
                );
        },
      );
      void reconcileLater() {
        unawaited(
          pending.then<void>(
            (response) => internalReconcileLateOutgoing(
              response,
              row,
              scope,
              user,
              anchor,
            ),
            onError: (Object error, StackTrace stack) {},
          ),
        );
      }

      final response =
          await Future.any<BackendChatResponse?>([
            pending,
            stop.future,
            acceptedTask.future,
          ]).timeout(
            runtime.outgoingAttemptTimeout,
            onTimeout: () {
              expired = true;
              reconcileLater();
              throw TimeoutException('mobile_send_wait_expired');
            },
          );
      if (response == null) {
        // The server already stored this task. A delayed HTTP response
        // cannot block the next send or justify dispatching this one again.
        reconcileLater();
        return;
      }
      if (response.criticalWritten == false) {
        throw const BackendException(
          'execution_outcome_unknown',
          statusCode: 503,
        );
      }
      // A replacement controller may already own a newer persisted snapshot.
      // Leave reconciliation to it rather than committing this disposed cache.
      if (runtime.session.disposed) return;
      await runtime.outbox.setState(row, null);
      confirmed = true;
      if (!callbacks.internalScopeStillLive(generation, scope)) {
        final live = callbacks.internalCaptureScope(runtime.session.generation);
        if (!runtime.session.disposed &&
            callbacks.internalOutboxScope(live) == row.scope) {
          runtime.outboxStates.remove(row.requestId);
          runtime.outboxRows.remove(row.requestId);
          callbacks.internalSettleSend(requestId: row.requestId);
          unawaited(callbacks.loadHistory(reconcileLocal: true));
        }
        return;
      }
      runtime.outboxStates.remove(row.requestId);
      runtime.outboxRows.remove(row.requestId);
      callbacks.internalEndLocalWait(requestId: row.requestId);
      await internalApplyChatResponse(
        response: response,
        userId: user.id,
        anchor: anchor,
      );
      final context = receiptContext;
      if (context != null && response.deliveryReceipt != null) {
        unawaited(
          _acknowledgeCanonicalReply(
            response,
            scope: scope,
            requestId: row.requestId,
            backend: context.backend,
            token: token,
            snapshot: context.scope,
          ),
        );
      }
    } catch (error) {
      if (confirmed || runtime.session.disposed) return;
      if (error is BackendException && error.isSessionNotFound) {
        runtime.onSessionInvalidated?.call();
      }
      final status = error is BackendException ? error.statusCode : null;
      final state = outboxStateForDispatchError(error, dispatched: dispatched);
      bool changed;
      try {
        changed = await runtime.outbox.setState(row, state, statusCode: status);
      } catch (_) {
        if (callbacks.internalScopeStillLive(generation, scope)) {
          callbacks.internalRenderOutgoing(
            row.withState(OutboxState.outcomeUnknown),
          );
        }
        rethrow;
      }
      if (changed &&
          callbacks.internalScopeStillLive(generation, scope) &&
          !runtime.acceptedRequestIds.contains(row.requestId)) {
        callbacks.internalRenderOutgoing(
          row.withState(state, statusCode: status),
        );
        if (state != OutboxState.outcomeUnknown && error is BackendException) {
          runtime.backendError = error.message;
        }
      }
    } finally {
      expired = true;
      _active.remove(row.requestId);
      runtime.conversationControl.forgetAdmission(row.requestId);
      runtime.taskAcceptances.remove(row.requestId);
      runtime.preDispatchStops.remove(row.requestId);
      if (callbacks.internalScopeStillLive(generation, scope)) {
        if (!confirmed) runtime.sent.removeWhere((m) => m.id == anchor.id);
        runtime.sending = _active.containsValue(generation);
        if (dispatched) {
          runtime.tasks.schedule(const Duration(milliseconds: 350));
        }
        callbacks.internalEndLocalWait(requestId: row.requestId);
        if (runtime.pollingEnabled && !runtime.sending) {
          callbacks.internalBeginNextQueuedWait(scope);
        }
        if (!runtime.session.playingSegments) runtime.himTyping = false;
        callbacks.notifyListeners();
        unawaited(
          callbacks.loadHistory(reconcileLocal: true, backgroundRefresh: true),
        );
        callbacks.internalFlushHistoryRefresh();
      }
    }
  }

  Future<void> _acknowledgeCanonicalReply(
    BackendChatResponse response, {
    required SessionScope scope,
    required String requestId,
    required BackendClient backend,
    required String token,
    required VoiceInputScope snapshot,
  }) async {
    final receipt = response.deliveryReceipt;
    final origin = scope.origin;
    final owner = scope.owner;
    final charId = scope.charId;
    if (receipt == null ||
        origin == null ||
        origin.isEmpty ||
        owner == null ||
        owner.isEmpty ||
        charId == null ||
        snapshot.grant.ownerId != owner ||
        snapshot.grant.charId != charId ||
        !receipt.matches(snapshot.grant, requestId, response.turnId)) {
      return;
    }

    bool stillLive() =>
        callbacks.internalScopeStillLive(scope.generation, scope) &&
        runtime.pollingEnabled &&
        token == runtime.accessToken &&
        snapshot.matches(runtime.voiceScope?.call()) &&
        receipt.matches(snapshot.grant, requestId, response.turnId) &&
        !runtime.conversationControl.hidden.contains(receipt.turnId) &&
        !runtime.conversationControl.hiddenRequests.contains(requestId);

    try {
      if (!stillLive()) return;
      final content = response.reply.trim();
      await runtime.settings.stashPendingMobileEnvelopes(
        [
          {
            'id': receipt.turnId,
            'turn_id': receipt.turnId,
            'request_id': requestId,
            'char_id': charId,
            'user_id': owner,
            'content': content,
            if (response.displayText != null)
              'display_text': response.displayText,
            if (response.artifacts.isNotEmpty)
              'artifacts': [
                for (final artifact in response.artifacts) artifact.toJson(),
              ],
            'timestamp': runtime.clock().millisecondsSinceEpoch / 1000.0,
          },
        ],
        origin: origin,
        owner: owner,
      );
      if (!stillLive()) return;
      // The native facade can be a no-op on platforms with no durable inbox.
      // Require the exact committed envelope, not a returned method call.
      final inbox = await runtime.settings.peekPendingMobileEnvelopes(
        origin: origin,
        owner: owner,
        charId: charId,
      );
      if (!stillLive() ||
          !inbox.any(
            (item) =>
                item.replayable &&
                item.origin == origin &&
                item.owner == owner &&
                item.charId == charId &&
                item.id == receipt.turnId &&
                item.turnId == receipt.turnId &&
                item.requestId == requestId &&
                item.content == content &&
                setEquals(
                  item.artifacts.map((artifact) => artifact.id).toSet(),
                  response.artifacts.map((artifact) => artifact.id).toSet(),
                ),
          )) {
        return;
      }
      await backend.acknowledgeChatDelivery(
        receipt,
        token: token,
        sessionId: snapshot.grant.sessionId,
        stillCurrent: stillLive,
      );
    } catch (_) {
      // A missing receipt never retries the chat or logs its proof.
    }
  }

  Future<void> internalReconcileLateOutgoing(
    BackendChatResponse response,
    OutboxEntry row,
    SessionScope scope,
    ChatMessage user,
    ChatMessage anchor,
  ) async {
    if (runtime.session.disposed || response.criticalWritten == false) return;
    try {
      await runtime.outbox.setState(row, null);
      if (runtime.session.disposed) return;
      final live = callbacks.internalCaptureScope(runtime.session.generation);
      if (callbacks.internalOutboxScope(live) != row.scope) return;
      final accepted = runtime.acceptedRequestIds.contains(row.requestId);
      final background = runtime.backgroundRequests.remove(row.requestId);
      runtime.outboxStates.remove(row.requestId);
      runtime.outboxRows.remove(row.requestId);
      callbacks.internalSettleSend(requestId: row.requestId);
      if (callbacks.internalScopeStillLive(scope.generation, scope) &&
          (!accepted ||
              (background &&
                  !runtime.conversationControl.hiddenRequests.contains(
                    row.requestId,
                  )))) {
        await internalApplyChatResponse(
          response: response,
          userId: user.id,
          anchor: anchor,
        );
      } else {
        callbacks.notifyListeners();
        unawaited(callbacks.loadHistory(reconcileLocal: true));
      }
    } catch (_) {
      callbacks.internalReportOutboxError(scope);
    }
  }

  Future<void> internalConfirmOutbox(
    String requestId,
    SessionScope scope,
  ) async {
    try {
      final rows = await runtime.outbox.readScope(
        callbacks.internalOutboxScope(scope),
      );
      final row = rows.where((row) => row.requestId == requestId).firstOrNull;
      if (row == null || !await runtime.outbox.setState(row, null)) return;
      if (!callbacks.internalScopeStillLive(scope.generation, scope)) return;
      runtime.outboxStates.remove(requestId);
      runtime.outboxRows.remove(requestId);
      callbacks.notifyListeners();
      callbacks.internalRequestOutboxDrain();
    } catch (_) {
      callbacks.internalReportOutboxError(scope);
    }
  }
}
