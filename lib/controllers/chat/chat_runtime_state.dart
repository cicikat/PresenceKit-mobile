import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/app_models.dart';
import '../../models/session_scope.dart';
import '../../services/app_settings_store.dart';
import '../../services/backend_client.dart';
import '../../services/device_services.dart';
import '../../services/mobile_outbox_store.dart';
import '../chat_session_coordinator.dart';
import '../mobile_realtime_controller.dart';
import '../chat_scroll_controller.dart';
import '../conversation_control.dart';
import 'chat_tasks.dart';

enum ChatDeliverySource { initialSync, catchUp, live }

class ChatRuntimeState {
  ChatRuntimeState({
    required this.backend,
    required this.token,
    required this.settings,
    required this.relay,
    VoiceService? voice,
    bool Function()? stickerEnabled,
    bool Function()? autoPlayVoice,
    String? Function()? deliveryOrigin,
    String? Function()? deliveryOwner,
    String? Function()? deliveryCharId,
    this.resolvePresenceSession,
    this.presenceBindError,
    this.voiceScope,
    this.onSessionInvalidated,
    this.onBeforeRefresh,
    Stream<void>? networkChanges,
    this.localWaitTimeout = const Duration(seconds: 120),
    this.outgoingAttemptTimeout = const Duration(seconds: 120),
    this.queueWaitTimeout = const Duration(minutes: 1),
  }) : outbox = MobileOutboxStore(
         settings.loadChatOutbox,
         settings.saveChatOutbox,
       ),
       voice = voice ?? const VoiceService(AppSettingsStore()),
       stickerEnabled = stickerEnabled ?? internalAlwaysEnabled,
       autoPlayVoice = autoPlayVoice ?? internalAlwaysDisabled,
       deliveryOrigin = deliveryOrigin ?? internalAlwaysNull,
       deliveryOwner = deliveryOwner ?? internalAlwaysNull,
       deliveryCharId = deliveryCharId ?? internalAlwaysNull;
  static const initialVisibleMessageCount = 80;
  static const visibleMessageStep = 50;
  static const staleDeliveryThreshold = Duration(seconds: 15);
  static const revealCps = 40.0;
  final BackendClient Function() backend;
  final String? Function() token;
  final SettingsStore settings;
  final RelayStatusService relay;
  final VoiceService voice;
  final bool Function() stickerEnabled;
  final bool Function() autoPlayVoice;
  final String? Function() deliveryOrigin;
  final String? Function() deliveryOwner;
  final String? Function() deliveryCharId;
  final Future<PresenceSessionGrant?> Function({
    required String charId,
    bool force,
  })?
  resolvePresenceSession;
  final String? Function()? presenceBindError;
  final VoiceInputScope? Function()? voiceScope;
  final VoidCallback? onSessionInvalidated;
  final Future<void> Function()? onBeforeRefresh;
  String? pendingHandoffError;
  String? boundDeliveryOrigin;
  String? boundDeliveryOwner;
  final ChatScrollController scrollController = ChatScrollController();
  bool controlRereadDates = false;
  late final ConversationControl conversationControl;
  late final ChatTasks tasks;
  bool controlBusy = false;
  final List<ChatMessage> history = [];
  final List<ChatMessage> sent = [];
  final List<String> availableDates = [];
  final List<String> loadedDates = [];
  final List<String> seenIds = [];
  final Set<String> syncReplyIds = {};
  final Set<String> acceptedRequestIds = {};
  final Set<String> backgroundRequests = {};
  final Map<String, Stopwatch> replyClocks = {};
  final Map<String, DateTime> recentReplies = {};
  final Map<String, String> recentIdsByFingerprint = {};
  final MobileOutboxStore outbox;
  final Map<String, OutboxState> outboxStates = {};
  final Map<String, OutboxEntry> outboxRows = {};
  final Set<String> restoredUnknownRequestIds = {};
  final Map<String, Future<bool>> enqueueEvents = {};
  int? drainGeneration;
  bool drainRequested = false;
  String? outboxError;
  Timer? pollTimer;
  StreamSubscription<void>? networkSubscription;
  BackendClient? receivingBackend;
  int receiveEpoch = 0;
  int receiveFailures = 0;
  int pollFailures = 0;
  bool probeAfterNetworkChange = false;
  String? syncError;
  bool get syncFailed => syncError != null || pendingHandoffError != null;
  bool pollingEnabled = true;
  final List<List<ChatMessage>> messageQueue = [];
  Completer<void>? revealWake;
  final ChatSessionCoordinator session = ChatSessionCoordinator();
  late final MobileRealtimeController realtime;
  Timer? localWaitTimer;
  final Duration localWaitTimeout;
  final Duration outgoingAttemptTimeout;
  final Duration queueWaitTimeout;
  Timer? queueExpiryTimer;
  final preDispatchStops = <String, Completer<BackendChatResponse>>{};
  final taskAcceptances = <String, Completer<BackendChatResponse?>>{};
  String? localWaitRequest;
  bool loadingHistory = false;
  bool loadingMoreHistory = false;
  bool noMoreHistory = false;
  bool historyLoaded = false;
  bool pollingMobile = false;
  bool mobileActive = false;
  bool showJumpToLatest = false;
  int visibleMessageLimit = initialVisibleMessageCount;
  int mobileReceivedCount = 0;
  int unreadHimCount = 0;
  int? lastAckedMobileSeq;
  String? backendError;
  String? historyError;
  String? mobileError;
  String? lastMobileContent;
  BackendChatResponse? lastBackendReply;
  ChatMessage? replyTarget;
  ReplyTarget? replyQuote;
  static const canonicalMediaCacheLimit = 32;
  final Map<String, Uint8List> canonicalMedia = {};
  final Map<String, Future<Uint8List?>> canonicalMediaInflight = {};

  /// Injectable clock for tests.
  DateTime Function() clock = DateTime.now;
  Future<void>? foregroundDelivery;
  static bool internalAlwaysEnabled() => true;
  static bool internalAlwaysDisabled() => false;
  static String? internalAlwaysNull() => null;
  bool get canStopGeneration =>
      conversationControl.executions.any(
        (row) => row['state'] != 'committing',
      ) ||
      sending;
  List<OutboxEntry> get pendingOutgoing =>
      outboxRows.values.toList()
        ..sort((a, b) => a.sequence.compareTo(b.sequence));
  bool get sending => session.sending;
  set sending(bool value) => session.sending = value;
  bool get himTyping =>
      session.himTyping ||
      localWaitRequest != null ||
      conversationControl.executions.any(
        (row) =>
            row['background'] != true &&
            const {'queued', 'running', 'committing'}.contains(row['state']),
      );
  set himTyping(bool value) => session.himTyping = value;
  String? get accessToken {
    final value = token()?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  List<List<ChatMessage>> get replyStores => [history, sent, ...messageQueue];
}
