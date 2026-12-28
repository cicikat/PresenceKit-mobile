import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/chat_artifact.dart';
import '../models/vault_models.dart';
import '../models/screen_context.dart';
import '../models/session_scope.dart';
import '../services/backend_client.dart';
import '../services/device_services.dart';
import '../services/network_status_service.dart';
import '../services/mobile_outbox_store.dart';
import 'mobile_realtime_controller.dart';
import 'chat_scroll_controller.dart';
import 'chat_draft_controller.dart';
import 'conversation_control.dart';
export 'chat/chat_turn_ordering.dart';

export 'chat/chat_runtime_state.dart' show ChatDeliverySource;
import 'chat/chat_connection.dart';
import 'chat/chat_outbox.dart';
import 'chat/chat_media.dart';
import 'chat/chat_dispatch.dart';
import 'chat/chat_reveal.dart';
import 'chat/chat_history.dart';
import 'chat/chat_receive.dart';
import 'chat/chat_runtime_state.dart';
import 'chat/chat_tasks.dart';

class ChatController extends ChangeNotifier {
  final _drafts = ChatDraftController();
  ChatDraft get draft => _drafts.select(
    origin: runtime.deliveryOrigin() ?? runtime.backend().baseUrl,
    owner: runtime.deliveryOwner(),
    character: runtime.deliveryCharId(),
    credential: runtime.accessToken,
  );
  ChatController({
    required BackendClient Function() backend,
    required String? Function() token,
    required SettingsStore settings,
    required RelayStatusService relay,
    VoiceService? voice,
    bool Function()? stickerEnabled,
    bool Function()? autoPlayVoice,
    String? Function()? deliveryOrigin,
    String? Function()? deliveryOwner,
    String? Function()? deliveryCharId,
    Future<PresenceSessionGrant?> Function({
      required String charId,
      bool force,
    })?
    resolvePresenceSession,
    String? Function()? presenceBindError,
    VoiceInputScope? Function()? voiceScope,
    VoidCallback? onSessionInvalidated,
    Future<void> Function()? onBeforeRefresh,
    void Function(CredentialRequest request)? onCredentialRequest,
    Stream<void>? networkChanges,
    Duration localWaitTimeout = const Duration(seconds: 120),
    Duration outgoingAttemptTimeout = const Duration(seconds: 120),
    Duration queueWaitTimeout = const Duration(minutes: 1),
  }) : runtime = ChatRuntimeState(
         backend: backend,
         token: token,
         settings: settings,
         relay: relay,
         voice: voice,
         stickerEnabled: stickerEnabled,
         autoPlayVoice: autoPlayVoice,
         deliveryOrigin: deliveryOrigin,
         deliveryOwner: deliveryOwner,
         deliveryCharId: deliveryCharId,
         resolvePresenceSession: resolvePresenceSession,
         presenceBindError: presenceBindError,
         voiceScope: voiceScope,
         onSessionInvalidated: onSessionInvalidated,
         onBeforeRefresh: onBeforeRefresh,
         localWaitTimeout: localWaitTimeout,
         outgoingAttemptTimeout: outgoingAttemptTimeout,
         queueWaitTimeout: queueWaitTimeout,
       ) {
    runtime.conversationControl = ConversationControl(
      backend: runtime.backend,
      token: () => runtime.accessToken,
      grant: () => _media.internalRequirePresenceGrant(),
      onSessionNotFound: runtime.onSessionInvalidated,
      scopeKey: () =>
          '${runtime.deliveryOrigin()}|${runtime.deliveryOwner()}|${runtime.deliveryCharId()}|${runtime.session.generation}',
      changed: (refresh) {
        if (runtime.session.disposed) return;
        for (final active in runtime.conversationControl.executions) {
          if (active['background'] != true) continue;
          final request = active['request_id'] as String;
          final signal = runtime.taskAcceptances[request];
          if (signal != null || runtime.outboxStates.containsKey(request)) {
            runtime.backgroundRequests.add(request);
          }
          if (signal != null && !signal.isCompleted) signal.complete(null);
          if (runtime.outboxStates.containsKey(request)) {
            _reveal.internalSettleSend(requestId: request);
          }
        }
        for (final request in runtime.conversationControl.hiddenRequests) {
          runtime.backgroundRequests.remove(request);
          if (runtime.outboxStates.containsKey(request)) {
            _reveal.internalSettleSend(requestId: request);
          }
        }
        for (final terminal in runtime.conversationControl.terminals) {
          final request = terminal['request_id'] as String;
          final signal = runtime.taskAcceptances[request];
          final state = terminal['state'];
          if (state == 'interrupted' || state == 'failed') {
            if (signal != null && !signal.isCompleted) {
              signal.completeError(TimeoutException('server_execution_ended'));
            }
            if (runtime.backgroundRequests.remove(request)) refresh = true;
            continue;
          }
          if (state != 'stopped' && state != 'completed') continue;
          if (state == 'stopped') runtime.backgroundRequests.remove(request);
          if (state == 'completed' &&
              (terminal['turn_id'] as String? ?? '').isEmpty) {
            continue;
          }
          if (signal != null && !signal.isCompleted) signal.complete(null);
          if (runtime.acceptedRequestIds.contains(request)) continue;
          final local = runtime.history
              .followedBy(runtime.sent)
              .where((row) => row.requestId == request)
              .toList();
          if (local.isEmpty && !runtime.outboxStates.containsKey(request)) {
            continue;
          }
          if (state == 'completed') refresh = true;
          _reveal.internalSettleSend(requestId: request);
          for (final store in [runtime.history, runtime.sent]) {
            for (var i = 0; i < store.length; i++) {
              if (store[i].requestId == request) {
                store[i] = store[i].copyWith(
                  turnId: terminal['turn_id'] as String?,
                  failed: false,
                  clearUncertain: true,
                );
              }
            }
          }
        }
        notifyListeners();
        if (refresh) {
          runtime.controlRereadDates = true;
          if (runtime.session.historyRead != null) {
            runtime.session.deferHistoryRefresh();
          }
          unawaited(
            _history.loadHistory(reconcileLocal: true, backgroundRefresh: true),
          );
        }
      },
    );
    runtime.tasks = ChatTasks(
      runtime,
      (request) => _reveal.internalSettleSend(requestId: request),
      notifyListeners,
    );
    _receive.onCredentialRequest = onCredentialRequest;
    runtime.realtime = MobileRealtimeController(
      backend: runtime.backend,
      token: () => runtime.accessToken,
      grant: () async {
        final charId = runtime.deliveryCharId();
        if (charId == null || runtime.resolvePresenceSession == null) {
          return null;
        }
        return runtime.resolvePresenceSession!(charId: charId, force: false);
      },
      isLive: () => runtime.pollingEnabled && !runtime.session.disposed,
      apply: _receive.internalApplyRealtimeFinal,
      onCredentialRequest: onCredentialRequest,
      controlChanged: () {
        moodRevision++;
        if (!runtime.session.disposed) notifyListeners();
        unawaited(runtime.conversationControl.sync().catchError((Object _) {}));
      },
    );
    runtime.scrollController.addListener(internalHandleScroll);
    runtime.networkSubscription =
        (networkChanges ?? const NetworkStatusService().changes).listen(
          (_) => _connection.internalHandleNetworkChange(),
          onError: (Object _) {},
        );
  }
  int moodRevision = 0;
  final ChatRuntimeState runtime;
  late final ChatConnection _connection = ChatConnection(
    runtime,
    ChatConnectionCallbacks(
      pollIfBackgroundUnavailable:
          ({ChatDeliverySource source = ChatDeliverySource.live}) =>
              _receive.pollIfBackgroundUnavailable(source: source),
      internalRequestOutboxDrain: () => _outbox.internalRequestOutboxDrain(),
      internalRestoreOutbox: (int generation) =>
          _outbox.internalRestoreOutbox(generation),
      loadHistory:
          ({bool reconcileLocal = false, bool backgroundRefresh = false}) =>
              _history.loadHistory(
                reconcileLocal: reconcileLocal,
                backgroundRefresh: backgroundRefresh,
              ),
      activateMobile: ({ChatDeliverySource source = ChatDeliverySource.live}) =>
          _receive.activateMobile(source: source),
      notifyListeners: () => notifyListeners(),
      internalEndLocalWait: ({String? requestId, bool uncertain = false}) =>
          _outbox.internalEndLocalWait(
            requestId: requestId,
            uncertain: uncertain,
          ),
      internalCaptureScope: (int generation) =>
          _media.internalCaptureScope(generation),
      internalScopeStillLive: (int generation, SessionScope scope) =>
          _media.internalScopeStillLive(generation, scope),
      internalSettleSend: ({int? userId, String? requestId}) =>
          _reveal.internalSettleSend(userId: userId, requestId: requestId),
      internalShouldReplayPending: (PendingMobileEnvelope envelope) =>
          _receive.internalShouldReplayPending(envelope),
      internalMergeIncomingRows: (List<ChatMessage> incoming) =>
          _history.internalMergeIncomingRows(incoming),
      internalPendingRows: (PendingMobileEnvelope envelope) =>
          _receive.internalPendingRows(envelope),
    ),
  );
  late final ChatOutbox _outbox = ChatOutbox(
    runtime,
    ChatOutboxCallbacks(
      notifyListeners: () => notifyListeners(),
      clearReplyTarget: () => clearReplyTarget(),
      internalCaptureScope: (int generation) =>
          _media.internalCaptureScope(generation),
      internalScopeStillLive: (int generation, SessionScope scope) =>
          _media.internalScopeStillLive(generation, scope),
      refreshConnection: () => _connection.refreshConnection(),
      internalExecuteOutgoing: (OutboxEntry row, SessionScope scope) =>
          _dispatch.internalExecuteOutgoing(row, scope),
    ),
  );
  late final ChatMedia _media = ChatMedia(runtime);
  late final ChatDispatch _dispatch = ChatDispatch(
    runtime,
    ChatDispatchCallbacks(
      loadHistory:
          ({bool reconcileLocal = false, bool backgroundRefresh = false}) =>
              _history.loadHistory(
                reconcileLocal: reconcileLocal,
                backgroundRefresh: backgroundRefresh,
              ),
      notifyListeners: () => notifyListeners(),
      internalBindUserTurn: (int id, String? turnId) =>
          _media.internalBindUserTurn(id, turnId),
      internalSettleSend: ({int? userId, String? requestId}) =>
          _reveal.internalSettleSend(userId: userId, requestId: requestId),
      internalShouldAppendSynchronousReply: (BackendChatResponse response) =>
          _history.internalShouldAppendSynchronousReply(response),
      internalAppendReply:
          (String reply, {String? displayText, String? turnId}) =>
              _reveal.internalAppendReply(
                reply,
                displayText: displayText,
                turnId: turnId,
              ),
      internalAppendArtifacts:
          (List<ChatArtifact> artifacts, {String? time, String? turnId}) =>
              _reveal.internalAppendArtifacts(
                artifacts,
                time: time,
                turnId: turnId,
              ),
      internalQueueExpired: (OutboxEntry row) =>
          _outbox.internalQueueExpired(row),
      internalStopQueued:
          (OutboxEntry row, OutboxState state, SessionScope scope) =>
              _outbox.internalStopQueued(row, state, scope),
      internalRenderOutgoing: (OutboxEntry row) =>
          _outbox.internalRenderOutgoing(row),
      internalNowLabel: () => _history.internalNowLabel(),
      internalBeginLocalWait: (String requestId, int generation) =>
          _outbox.internalBeginLocalWait(requestId, generation),
      internalWithLiveGrant:
          <T>({
            required SessionScope scope,
            required int generation,
            required Future<T> Function(PresenceSessionGrant grant) call,
          }) => _media.internalWithLiveGrant<T>(
            scope: scope,
            generation: generation,
            call: call,
          ),
      internalScopeStillLive: (int generation, SessionScope scope) =>
          _media.internalScopeStillLive(generation, scope),
      internalCaptureScope: (int generation) =>
          _media.internalCaptureScope(generation),
      internalOutboxScope: (SessionScope scope) =>
          _outbox.internalOutboxScope(scope),
      internalEndLocalWait: ({String? requestId, bool uncertain = false}) =>
          _outbox.internalEndLocalWait(
            requestId: requestId,
            uncertain: uncertain,
          ),
      internalBeginNextQueuedWait: (SessionScope scope) =>
          _outbox.internalBeginNextQueuedWait(scope),
      internalFlushHistoryRefresh: () => _history.internalFlushHistoryRefresh(),
      internalReportOutboxError: (SessionScope scope) =>
          _outbox.internalReportOutboxError(scope),
      internalRequestOutboxDrain: () => _outbox.internalRequestOutboxDrain(),
    ),
  );
  late final ChatReveal _reveal = ChatReveal(
    runtime,
    ChatRevealCallbacks(
      notifyListeners: () => notifyListeners(),
      internalEndLocalWait: ({String? requestId, bool uncertain = false}) =>
          _outbox.internalEndLocalWait(
            requestId: requestId,
            uncertain: uncertain,
          ),
      internalConfirmOutbox: (String requestId, SessionScope scope) =>
          _dispatch.internalConfirmOutbox(requestId, scope),
      internalCaptureScope: (int generation) =>
          _media.internalCaptureScope(generation),
      internalEnqueueOutgoing:
          (
            String text, {
            ReplyTarget? replyTo,
            List<PickedUploadFile> files = const [],
            String caption = '',
            String? voiceReceipt,
          }) => _outbox.internalEnqueueOutgoing(
            text,
            replyTo: replyTo,
            files: files,
            caption: caption,
            voiceReceipt: voiceReceipt,
          ),
      internalDateKey: (DateTime date) => _history.internalDateKey(date),
      internalNowLabel: () => _history.internalNowLabel(),
      internalMergeIncomingRows: (List<ChatMessage> incoming) =>
          _history.internalMergeIncomingRows(incoming),
      internalFlushHistoryRefresh: () => _history.internalFlushHistoryRefresh(),
    ),
  );
  late final ChatHistory _history = ChatHistory(
    runtime,
    ChatHistoryCallbacks(
      notifyListeners: () => notifyListeners(),
      internalCaptureScope: (int generation) =>
          _media.internalCaptureScope(generation),
      internalWithLiveGrant:
          <T>({
            required SessionScope scope,
            required int generation,
            required Future<T> Function(PresenceSessionGrant grant) call,
          }) => _media.internalWithLiveGrant<T>(
            scope: scope,
            generation: generation,
            call: call,
          ),
      internalSettleSend: ({int? userId, String? requestId}) =>
          _reveal.internalSettleSend(userId: userId, requestId: requestId),
      scrollToBottom: ({bool animate = true}) =>
          scrollToBottom(animate: animate),
      internalFollowIncoming: (int unread) =>
          _reveal.internalFollowIncoming(unread),
      internalSplitSegments: (String text) =>
          _reveal.internalSplitSegments(text),
    ),
  );
  late final ChatReceive _receive = ChatReceive(
    runtime,
    ChatReceiveCallbacks(
      internalSettleSend: ({int? userId, String? requestId}) =>
          _reveal.internalSettleSend(userId: userId, requestId: requestId),
      internalObserveReplyApply: (String? requestId) =>
          _outbox.internalObserveReplyApply(requestId),
      internalDateKey: (DateTime date) => _history.internalDateKey(date),
      internalMergeIncomingRows: (List<ChatMessage> incoming) =>
          _history.internalMergeIncomingRows(incoming),
      internalRememberReply: (String text, {String? msgId}) =>
          _history.internalRememberReply(text, msgId: msgId),
      notifyListeners: () => notifyListeners(),
      internalFollowIncoming: (int unread) =>
          _reveal.internalFollowIncoming(unread),
      internalReplayPendingEnvelopes: () =>
          _connection.internalReplayPendingEnvelopes(),
      internalCaptureScope: (int generation) =>
          _media.internalCaptureScope(generation),
      internalHistoryContainsIdentity:
          (String identity, {required String content}) => _history
              .internalHistoryContainsIdentity(identity, content: content),
      internalIsRecentReply: (String text, {String? msgId}) =>
          _history.internalIsRecentReply(text, msgId: msgId),
      internalMatchesLoadedHistory: (String text) =>
          _history.internalMatchesLoadedHistory(text),
      internalSplitSegments: (String text) =>
          _reveal.internalSplitSegments(text),
      internalAppendSegments:
          (
            List<String> parts, {
            String? time,
            List<String?>? displayParts,
            String? turnId,
            DateTime? timestamp,
          }) => _reveal.internalAppendSegments(
            parts,
            time: time,
            displayParts: displayParts,
            turnId: turnId,
            timestamp: timestamp,
          ),
      internalAppendSticker: (StickerPayload sticker, {String? time}) =>
          _reveal.internalAppendSticker(sticker, time: time),
      internalAppendArtifacts:
          (List<ChatArtifact> artifacts, {String? time, String? turnId}) =>
              _reveal.internalAppendArtifacts(
                artifacts,
                time: time,
                turnId: turnId,
              ),
      internalSynthesizeAndPlay: (String text) =>
          _reveal.internalSynthesizeAndPlay(text),
    ),
  );
  static const initialVisibleMessageCount =
      ChatRuntimeState.initialVisibleMessageCount;
  static const visibleMessageStep = ChatRuntimeState.visibleMessageStep;
  static const revealCps = ChatRuntimeState.revealCps;
  String? get pendingHandoffError => runtime.pendingHandoffError;
  set pendingHandoffError(String? value) => runtime.pendingHandoffError = value;
  ChatScrollController get scrollController => runtime.scrollController;
  ConversationControl get conversationControl => runtime.conversationControl;
  bool get controlBusy => runtime.controlBusy;
  set controlBusy(bool value) => runtime.controlBusy = value;
  List<ChatMessage> get history => runtime.history;
  List<ChatMessage> get sent => runtime.sent;
  List<ChatMessage> get timeline =>
      runtime.tasks.project([...history, ...sent]);
  Future<void> refreshTasks() => runtime.tasks.sync();
  String? get outboxError => runtime.outboxError;
  set outboxError(String? value) => runtime.outboxError = value;
  MobileRealtimeController get realtime => runtime.realtime;
  Duration get localWaitTimeout => runtime.localWaitTimeout;
  Duration get outgoingAttemptTimeout => runtime.outgoingAttemptTimeout;
  Duration get queueWaitTimeout => runtime.queueWaitTimeout;
  bool get loadingHistory => runtime.loadingHistory;
  set loadingHistory(bool value) => runtime.loadingHistory = value;
  bool get loadingMoreHistory => runtime.loadingMoreHistory;
  set loadingMoreHistory(bool value) => runtime.loadingMoreHistory = value;
  bool get noMoreHistory => runtime.noMoreHistory;
  set noMoreHistory(bool value) => runtime.noMoreHistory = value;
  bool get historyLoaded => runtime.historyLoaded;
  set historyLoaded(bool value) => runtime.historyLoaded = value;
  bool get pollingMobile => runtime.pollingMobile;
  set pollingMobile(bool value) => runtime.pollingMobile = value;
  bool get mobileActive => runtime.mobileActive;
  set mobileActive(bool value) => runtime.mobileActive = value;
  bool get showJumpToLatest => runtime.showJumpToLatest;
  set showJumpToLatest(bool value) => runtime.showJumpToLatest = value;
  int get visibleMessageLimit => runtime.visibleMessageLimit;
  set visibleMessageLimit(int value) => runtime.visibleMessageLimit = value;
  int get mobileReceivedCount => runtime.mobileReceivedCount;
  set mobileReceivedCount(int value) => runtime.mobileReceivedCount = value;
  int get unreadHimCount => runtime.unreadHimCount;
  set unreadHimCount(int value) => runtime.unreadHimCount = value;
  int? get lastAckedMobileSeq => runtime.lastAckedMobileSeq;
  set lastAckedMobileSeq(int? value) => runtime.lastAckedMobileSeq = value;
  String? get backendError => runtime.backendError;
  set backendError(String? value) => runtime.backendError = value;
  String? get historyError => runtime.historyError;
  set historyError(String? value) => runtime.historyError = value;
  bool get syncFailed => runtime.syncFailed;
  String? get mobileError => runtime.mobileError;
  set mobileError(String? value) => runtime.mobileError = value;
  String? get lastMobileContent => runtime.lastMobileContent;
  set lastMobileContent(String? value) => runtime.lastMobileContent = value;
  BackendChatResponse? get lastBackendReply => runtime.lastBackendReply;
  set lastBackendReply(BackendChatResponse? value) =>
      runtime.lastBackendReply = value;
  ChatMessage? get replyTarget => runtime.replyTarget;
  ReplyTarget? get replyQuote => runtime.replyQuote;
  set replyTarget(ChatMessage? value) {
    runtime.replyTarget = value;
    runtime.replyQuote = value == null
        ? null
        : ReplyTarget.fromMessage(
            value,
            messages: [...runtime.history, ...runtime.sent],
          );
  }

  DateTime Function() get clock => runtime.clock;
  set clock(DateTime Function() value) => runtime.clock = value;
  bool get canStopGeneration => runtime.canStopGeneration;
  List<OutboxEntry> get pendingOutgoing => runtime.pendingOutgoing;
  bool get sending => runtime.sending;
  set sending(bool value) => runtime.sending = value;
  bool get himTyping => runtime.himTyping;
  set himTyping(bool value) => runtime.himTyping = value;
  Future<void> stopGeneration() => _outbox.stopGeneration();
  Future<void> deleteRound(ChatMessage message) => _outbox.deleteRound(message);
  OutboxState? deliveryState(ChatMessage message) =>
      _outbox.deliveryState(message);
  ChatMessage? messageForOutgoing(String requestId) =>
      _outbox.messageForOutgoing(requestId);
  Future<void> start() => _connection.start();
  void pausePolling() => _connection.pausePolling();
  void resumePolling() => _connection.resumePolling();
  Future<void> catchUpFromNotification() =>
      _connection.catchUpFromNotification();
  Future<void> refreshConnection() => _connection.refreshConnection();
  Future<void> resetForConnectionChange({bool restart = true}) =>
      _connection.resetForConnectionChange(restart: restart);
  Future<bool> send(String text, {ReplyTarget? replyToOverride}) =>
      _outbox.send(text, replyToOverride: replyToOverride);
  Future<void> hideUnanswered(ChatMessage message) =>
      _outbox.hideUnanswered(message);
  Future<void> removeFromOutbox(ChatMessage message) =>
      _outbox.removeFromOutbox(message);
  Future<void> skipOutgoing(ChatMessage message) =>
      _outbox.skipOutgoing(message);
  Future<String> loadReasoning(String turnId) => _media.loadReasoning(turnId);
  Future<Uint8List?> loadCanonicalMedia(ChatMediaRef ref) =>
      _media.loadCanonicalMedia(ref);
  Object get artifactPreviewScope => (
    runtime.session.generation,
    runtime.deliveryOrigin(),
    runtime.deliveryOwner(),
    runtime.deliveryCharId(),
  );

  Future<Uint8List> fetchArtifactBytes(
    ChatArtifact artifact, {
    void Function(int received, int? total)? onProgress,
  }) => _media.fetchArtifactBytes(artifact, onProgress: onProgress);
  bool canCancelMessage(ChatMessage message) =>
      _outbox.canCancelMessage(message);
  Future<void> cancelQueuedMessage(ChatMessage message) =>
      _outbox.cancelQueuedMessage(message);
  void skipReveal() => _reveal.skipReveal();
  Future<void> loadHistory({
    bool reconcileLocal = false,
    bool backgroundRefresh = false,
  }) => _history.loadHistory(
    reconcileLocal: reconcileLocal,
    backgroundRefresh: backgroundRefresh,
  );
  Future<void> loadOlderHistory() => _history.loadOlderHistory();
  Future<void> activateMobile({
    ChatDeliverySource source = ChatDeliverySource.live,
  }) => _receive.activateMobile(source: source);
  Future<void> pollIfBackgroundUnavailable({
    ChatDeliverySource source = ChatDeliverySource.live,
  }) => _receive.pollIfBackgroundUnavailable(source: source);
  Future<void> pollMobile({
    ChatDeliverySource source = ChatDeliverySource.live,
    bool? animate,
  }) => _receive.pollMobile(source: source, animate: animate);
  Future<void> uploadFiles(
    List<PickedUploadFile> files, {
    required String preview,
    String message = '',
  }) => _reveal.uploadFiles(files, preview: preview, message: message);
  @override
  void notifyListeners() {
    for (final store in runtime.replyStores) {
      store.removeWhere(_outbox.isWithdrawn);
    }
    runtime.scrollController.preserveBeforeLayout();
    super.notifyListeners();
  }

  void setReplyTarget(ChatMessage message) {
    replyTarget = message;
    notifyListeners();
  }

  bool canRetryMessage(ChatMessage message) {
    final row = runtime.outboxRows[message.requestId];
    return row != null &&
        !runtime.acceptedRequestIds.contains(row.requestId) &&
        (row.locallyStopped ||
            row.state == OutboxState.retryableFailed ||
            (row.state == OutboxState.blocked &&
                (row.statusCode == 401 || row.statusCode == 403)));
  }

  void retryMessage(ChatMessage message) {
    final requestId = message.requestId;
    if (message.role != 'you' || requestId == null) return;
    unawaited(_outbox.internalRetryOutgoing(requestId));
  }

  void clearReplyTarget() {
    if (runtime.replyTarget == null) return;
    replyTarget = null;
    notifyListeners();
  }

  void markRevealStarted(ChatMessage message) {
    final index = runtime.sent.indexWhere((m) => m.id == message.id);
    if (index < 0 || !runtime.sent[index].animate) return;
    runtime.sent[index] = runtime.sent[index].settled();
  }

  void internalHandleScroll() {
    if (!runtime.scrollController.hasClients) return;
    final position = runtime.scrollController.position;
    if (runtime.scrollController.following) {
      if (runtime.showJumpToLatest || runtime.unreadHimCount != 0) {
        runtime.showJumpToLatest = false;
        runtime.unreadHimCount = 0;
        notifyListeners();
      }
    } else if (!runtime.showJumpToLatest) {
      runtime.showJumpToLatest = true;
      notifyListeners();
    }
    if (position.extentBefore < 200) {
      final total = timeline.length;
      if (!internalRevealOlder(total)) unawaited(_history.loadOlderHistory());
    }
  }

  bool internalRevealOlder(int total) {
    if (runtime.visibleMessageLimit >= total) return false;
    runtime.visibleMessageLimit = math.min(
      total,
      runtime.visibleMessageLimit + ChatRuntimeState.visibleMessageStep,
    );
    notifyListeners();
    return true;
  }

  void scrollToBottom({bool animate = true}) {
    runtime.scrollController.follow();
    if (runtime.showJumpToLatest) {
      runtime.showJumpToLatest = false;
      runtime.unreadHimCount = 0;
      notifyListeners();
    }
    runtime.scrollController.followAfterLayout();
  }

  @override
  void dispose() {
    _drafts.dispose();
    runtime.session.markDisposed();
    runtime.queueExpiryTimer?.cancel();
    for (final stop in runtime.preDispatchStops.values) {
      if (!stop.isCompleted) stop.completeError(StateError('outbox_disposed'));
    }

    _connection.pausePolling();
    unawaited(runtime.networkSubscription?.cancel());
    runtime.canonicalMedia.clear();
    runtime.canonicalMediaInflight.clear();
    runtime.scrollController.removeListener(internalHandleScroll);
    runtime.scrollController.dispose();
    final token = runtime.accessToken;
    if (token != null) {
      unawaited(
        runtime
            .backend()
            .deactivateMobile(token: token)
            .then<void>((_) {})
            .catchError((_) {}),
      );
    }
    super.dispose();
  }
}
