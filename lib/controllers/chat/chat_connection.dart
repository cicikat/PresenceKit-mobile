import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../models/app_models.dart';
import '../../models/session_scope.dart';

import 'chat_runtime_state.dart';

class ChatConnectionCallbacks {
  ChatConnectionCallbacks({
    required this.pollIfBackgroundUnavailable,
    required this.internalRequestOutboxDrain,
    required this.internalRestoreOutbox,
    required this.loadHistory,
    required this.activateMobile,
    required this.notifyListeners,
    required this.internalEndLocalWait,
    required this.internalCaptureScope,
    required this.internalScopeStillLive,
    required this.internalSettleSend,
    required this.internalShouldReplayPending,
    required this.internalMergeIncomingRows,
    required this.internalPendingRows,
  });
  final Future<void> Function({ChatDeliverySource source})
  pollIfBackgroundUnavailable;
  final void Function() internalRequestOutboxDrain;
  final Future<void> Function(int generation) internalRestoreOutbox;
  final Future<void> Function({bool reconcileLocal, bool backgroundRefresh})
  loadHistory;
  final Future<void> Function({ChatDeliverySource source}) activateMobile;
  final void Function() notifyListeners;
  final void Function({String? requestId, bool uncertain}) internalEndLocalWait;
  final SessionScope Function(int generation) internalCaptureScope;
  final bool Function(int generation, SessionScope scope)
  internalScopeStillLive;
  final bool Function({int? userId, String? requestId}) internalSettleSend;
  final bool Function(PendingMobileEnvelope envelope)
  internalShouldReplayPending;
  final List<ChatMessage> Function(List<ChatMessage> incoming)
  internalMergeIncomingRows;
  final List<ChatMessage> Function(PendingMobileEnvelope envelope)
  internalPendingRows;
}

class ChatConnection {
  ChatConnection(this.runtime, this.callbacks);
  final ChatRuntimeState runtime;
  final ChatConnectionCallbacks callbacks;

  Future<void> start() async {
    if (runtime.accessToken == null) return;
    if (runtime.session.disposed) return;
    runtime.pollingEnabled = true;
    runtime.conversationControl.start();
    if (runtime.session.initialSync != null) {
      return runtime.session.initialSync!;
    }
    if (runtime.session.initialSyncComplete) {
      unawaited(runtime.tasks.sync());
      runtime.realtime.start();
      internalEnsurePollTimer();
      await callbacks.pollIfBackgroundUnavailable();
      return;
    }
    runtime.pollTimer?.cancel();
    runtime.pollTimer = null;
    final work = internalStartInitialSync();
    runtime.session.initialSync = work;
    try {
      await work;
    } finally {
      if (identical(runtime.session.initialSync, work)) {
        runtime.session.initialSync = null;
        callbacks.internalRequestOutboxDrain();
      }
    }
  }

  Future<void> internalStartInitialSync() async {
    final generation = runtime.session.generation;
    await runtime.onBeforeRefresh?.call();
    if (runtime.session.isStale(generation)) return;
    await callbacks.internalRestoreOutbox(generation);
    if (runtime.session.isStale(generation)) return;
    final historyWork = callbacks.loadHistory(reconcileLocal: true);
    await internalReplayPendingEnvelopes();
    if (runtime.session.isStale(generation)) return;
    await callbacks.activateMobile(source: ChatDeliverySource.initialSync);
    if (runtime.session.isStale(generation)) return;
    internalEnsurePollTimer();
    await historyWork;
    if (runtime.session.isStale(generation)) return;
    unawaited(runtime.tasks.sync());
    runtime.realtime.start();
    if (runtime.historyLoaded && runtime.historyError == null) {
      runtime.session.initialSyncComplete = true;
    }
    internalEnsurePollTimer();
  }

  void internalEnsurePollTimer({Duration delay = Duration.zero}) {
    if (runtime.pollTimer != null ||
        !runtime.pollingEnabled ||
        runtime.session.disposed ||
        runtime.accessToken == null) {
      return;
    }
    final epoch = runtime.receiveEpoch;
    runtime.pollTimer = Timer(delay, () {
      runtime.pollTimer = null;
      unawaited(internalReceiveCycle(epoch));
    });
  }

  Future<void> internalReceiveCycle(int epoch) async {
    try {
      await callbacks.pollIfBackgroundUnavailable();
    } catch (error) {
      if (epoch == runtime.receiveEpoch && !runtime.session.disposed) {
        runtime.syncError = error.toString();
        callbacks.notifyListeners();
      }
    } finally {
      if (runtime.pollingEnabled &&
          !runtime.session.disposed &&
          epoch == runtime.receiveEpoch) {
        final failed =
            runtime.mobileError != null ||
            runtime.pollFailures > 0 ||
            runtime.syncFailed;
        runtime.receiveFailures = !failed
            ? 0
            : math.min(runtime.receiveFailures + 1, 5);
        internalEnsurePollTimer(
          delay: !failed
              ? const Duration(milliseconds: 100)
              : Duration(seconds: 1 << (runtime.receiveFailures - 1)),
        );
      }
    }
  }

  void internalCancelReceiveWork() {
    runtime.tasks.stop();
    runtime.realtime.stop();
    _cancelPoll();
  }

  void _cancelPoll() {
    runtime.receiveEpoch++;
    runtime.pollTimer?.cancel();
    runtime.pollTimer = null;
    final current = runtime.backend();
    final previous = runtime.receivingBackend;
    if (previous != null && !identical(previous, current)) {
      previous.cancelMobileReceive();
    }
    current.cancelMobileReceive();
    runtime.foregroundDelivery = null;
    runtime.pollingMobile = false;
  }

  void internalHandleNetworkChange() {
    if (!runtime.pollingEnabled || runtime.session.disposed) return;
    internalCancelReceiveWork();
    runtime.backend().resetConnectionPool();
    unawaited(runtime.tasks.sync());
    runtime.receiveFailures = 0;
    runtime.probeAfterNetworkChange = true;
    runtime.realtime.start();
    internalEnsurePollTimer();
  }

  void pausePolling() {
    runtime.conversationControl.stop();
    final waiting =
        runtime.localWaitRequest != null || runtime.session.himTyping;
    callbacks.internalEndLocalWait(uncertain: true);
    runtime.himTyping = false;
    if (waiting && !runtime.session.disposed) callbacks.notifyListeners();
    runtime.pollingEnabled = false;
    internalCancelReceiveWork();
  }

  void resumePolling() {
    runtime.conversationControl.start();
    runtime.pollingEnabled = true;
    internalCancelReceiveWork();
    runtime.backend().resetConnectionPool();
    runtime.realtime.start();
    if (!runtime.session.initialSyncComplete) {
      unawaited(start());
      return;
    }
    unawaited(refreshConnection());
  }

  Future<void> catchUpFromNotification() async {
    await refreshConnection();
    if (!runtime.session.disposed && runtime.scrollController.following) {
      runtime.scrollController.followAfterLayout();
    }
  }

  Future<void> internalReplayPendingEnvelopes() async {
    final generation = runtime.session.generation;
    final epoch = runtime.receiveEpoch;
    final scope = callbacks.internalCaptureScope(generation);
    runtime.pendingHandoffError = null;
    try {
      final pending = await runtime.settings.peekPendingMobileEnvelopes(
        origin: runtime.deliveryOrigin(),
        owner: runtime.deliveryOwner(),
        charId: runtime.deliveryCharId(),
      );
      if (!callbacks.internalScopeStillLive(generation, scope) ||
          epoch != runtime.receiveEpoch) {
        return;
      }
      final fresh = <PendingMobileEnvelope>[];
      final replayed = <String>{};
      for (final envelope in pending) {
        if (runtime.conversationControl.hidden.contains(envelope.identity) ||
            runtime.conversationControl.hiddenRequests.contains(
              envelope.requestId,
            )) {
          continue;
        }
        if (envelope.identity != null && !replayed.add(envelope.identity!)) {
          continue;
        }
        if (envelope.requestId != null && envelope.charId == scope.charId) {
          callbacks.internalSettleSend(requestId: envelope.requestId);
        }
        if (!callbacks.internalShouldReplayPending(envelope)) continue;
        fresh.add(envelope);
        final identity = envelope.identity;
        if (identity != null && !runtime.seenIds.contains(identity)) {
          runtime.seenIds.add(identity);
          while (runtime.seenIds.length > 200) {
            runtime.seenIds.removeAt(0);
          }
        }
      }
      if (fresh.isNotEmpty) {
        runtime.sent.addAll(
          callbacks.internalMergeIncomingRows([
            for (final envelope in fresh)
              ...callbacks.internalPendingRows(envelope),
          ]),
        );
        runtime.mobileReceivedCount += fresh.length;
        runtime.lastMobileContent = fresh.last.content;
        await runtime.settings.saveSeenMobileMessageIds(
          List.unmodifiable(runtime.seenIds),
          origin: runtime.deliveryOrigin(),
          owner: runtime.deliveryOwner(),
        );
        if (!callbacks.internalScopeStillLive(generation, scope) ||
            epoch != runtime.receiveEpoch) {
          return;
        }
        callbacks.notifyListeners();
      }
      if (!callbacks.internalScopeStillLive(generation, scope) ||
          epoch != runtime.receiveEpoch) {
        return;
      }
      await runtime.settings.ackPendingMobileEnvelopes(
        pending,
        origin: scope.origin,
        owner: scope.owner,
        charId: scope.charId,
      );
    } on MissingPluginException catch (e) {
      if (!callbacks.internalScopeStillLive(generation, scope) ||
          epoch != runtime.receiveEpoch) {
        return;
      }
      runtime.pendingHandoffError = e.message ?? e.toString();
    } on PlatformException catch (e) {
      if (!callbacks.internalScopeStillLive(generation, scope) ||
          epoch != runtime.receiveEpoch) {
        return;
      }
      runtime.pendingHandoffError = e.message ?? e.code;
    } catch (e) {
      if (!callbacks.internalScopeStillLive(generation, scope) ||
          epoch != runtime.receiveEpoch) {
        return;
      }
      runtime.pendingHandoffError = e.toString();
    }
    if (callbacks.internalScopeStillLive(generation, scope)) {
      callbacks.notifyListeners();
    }
  }

  Future<void> refreshConnection() {
    final existing = runtime.session.refresh;
    if (existing != null) return existing;
    late final Future<void> work;
    work = internalRefreshConnection().whenComplete(() {
      if (identical(runtime.session.refresh, work)) {
        runtime.session.refresh = null;
        callbacks.internalRequestOutboxDrain();
      }
    });
    runtime.session.refresh = work;
    return work;
  }

  Future<void> internalRefreshConnection() async {
    if (runtime.accessToken == null) return;
    final generation = runtime.session.generation;
    if (runtime.session.initialSync != null) await runtime.session.initialSync;
    if (runtime.session.isStale(generation)) return;
    // Replace the long poll without closing unrelated in-flight sends.
    _cancelPoll();
    final epoch = runtime.receiveEpoch;
    bool stale() =>
        runtime.session.isStale(generation) || epoch != runtime.receiveEpoch;
    try {
      await runtime.onBeforeRefresh?.call();
      if (stale()) return;
      await callbacks.internalRestoreOutbox(generation);
      if (stale()) return;
      await internalReplayPendingEnvelopes();
      if (stale()) return;
      final historyWork = callbacks.loadHistory(reconcileLocal: true);
      unawaited(runtime.tasks.sync());
      await callbacks.activateMobile(source: ChatDeliverySource.catchUp);
      if (stale()) return;
      if (runtime.mobileActive && runtime.mobileError == null) {
        runtime.backendError = null;
      }
      callbacks.notifyListeners();
      internalEnsurePollTimer();
      await historyWork;
    } finally {
      if (epoch == runtime.receiveEpoch) internalEnsurePollTimer();
    }
  }

  Future<void> resetForConnectionChange({bool restart = true}) async {
    runtime.tasks.stop(clear: true);
    runtime.conversationControl.stop(reset: true);
    runtime.controlRereadDates = false;
    runtime.session.beginEpoch();
    for (final stop in runtime.preDispatchStops.values) {
      if (!stop.isCompleted) {
        stop.completeError(StateError('outbox_scope_changed'));
      }
    }
    runtime.queueExpiryTimer?.cancel();
    pausePolling();
    runtime.realtime.stop(reset: true);
    runtime.session.initialSync = null;
    runtime.session.refresh = null;
    runtime.foregroundDelivery = null;
    runtime.acceptedRequestIds.clear();
    runtime.backgroundRequests.clear();
    runtime.replyClocks.clear();

    runtime.messageQueue.clear();
    runtime.outboxStates.clear();
    runtime.outboxRows.clear();
    runtime.restoredUnknownRequestIds.clear();
    runtime.scrollController.reset();
    runtime.showJumpToLatest = false;
    runtime.unreadHimCount = 0;
    runtime.replyTarget = null;
    runtime.replyQuote = null;
    runtime.outboxError = null;
    if (runtime.revealWake?.isCompleted == false) {
      runtime.revealWake!.complete();
    }
    if (runtime.session.historyRead != null) await runtime.session.historyRead;
    runtime.session.clearLiveWork();
    runtime.pollingMobile = false;
    pausePolling();
    runtime.history.clear();
    runtime.sent.clear();
    runtime.availableDates.clear();
    runtime.loadedDates.clear();
    runtime.historyLoaded = false;
    runtime.noMoreHistory = false;
    runtime.lastBackendReply = null;
    runtime.backendError = null;
    runtime.historyError = null;
    runtime.mobileError = null;
    runtime.mobileActive = false;
    runtime.pollFailures = 0;
    runtime.probeAfterNetworkChange = false;
    runtime.syncError = null;
    runtime.pendingHandoffError = null;
    callbacks.notifyListeners();
    if (restart) await start();
  }
}
