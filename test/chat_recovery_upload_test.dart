import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/widgets/chat_delivery_details.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/screen_context.dart';
import 'package:presencekit_mobile/models/session_scope.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/services/mobile_outbox_store.dart';

class _Settings extends AppSettingsStore {
  List<PendingMobileEnvelope> pending = const [];
  List<String> seen = const [];
  Object? pendingError;
  int consumeCalls = 0;
  bool backgroundRunning = false;
  String? outboxSnapshot;

  @override
  Future<String?> loadChatOutbox() async => outboxSnapshot;

  @override
  Future<void> saveChatOutbox(String value) async => outboxSnapshot = value;

  @override
  Future<bool> isBackgroundNotificationServiceRunning() async =>
      backgroundRunning;
  @override
  Future<List<String>> loadSeenMobileMessageIds() async => seen;

  @override
  Future<List<PendingMobileEnvelope>> peekPendingMobileEnvelopes({
    String? origin,
    String? owner,
    String? charId,
  }) async {
    consumeCalls += 1;
    final error = pendingError;
    if (error != null) throw error;
    return pending;
  }
}

class _Backend extends BackendClient {
  _Backend(superStore)
    : super(baseUrl: 'http://localhost:8080', settingsStore: superStore);
  bool offline = true;
  ChatLogDay? day;
  final Map<String, ChatLogDay> days = {};
  Map<String, dynamic> controlState = {
    'revision': 1,
    'executions': [],
    'visibility': [],
  };
  @override
  Future<Map<String, dynamic>> conversationState({
    required String token,
    required String sessionId,
  }) async => controlState;
  int activations = 0;
  int historyReads = 0;
  int uploads = 0;
  int chats = 0;
  int? wait;
  String? caption;
  List<PickedUploadFile>? uploaded;
  Completer<void>? gate;
  Completer<void>? historyGate;
  Completer<void>? sendGate;
  Completer<void>? pollGate;
  bool pollFailure = false;
  String? replyDisplayText;
  int sessionMisses = 0;
  bool dropCompletedResponse = false;
  int chatExecutions = 0;
  bool omitTurnId = false;
  bool interrupted = false;
  bool networkDown = false;
  bool authRejected = false;
  int? rejectionStatus;
  List<MobilePollMessage> pollMessages = const [];
  int uploadExecutions = 0;
  final uploadedRequestIds = <String?>[];
  final _completedChats = <String, BackendChatResponse>{};
  final _completedUploads = <String, BackendChatResponse>{};
  int historySessionMisses = 0;
  final sentSessionIds = <String?>[];
  final sentRequestIds = <String?>[];
  final sentVoiceReceipts = <String?>[];
  final sentReplyTargets = <ReplyTarget?>[];
  final historySessionIds = <String?>[];
  Uint8List? mediaBytes;
  int mediaDownloads = 0;
  Completer<void>? mediaGate;
  @override
  Future<ChatLogDates> loadChatLogDates({
    required String token,
    String? sessionId,
    String? characterId,
  }) async {
    historyReads++;
    historySessionIds.add(sessionId);
    if (historySessionMisses > 0) {
      historySessionMisses -= 1;
      throw const BackendException('session_not_found', statusCode: 404);
    }
    if (offline) throw const BackendException('offline');
    return ChatLogDates.fromJson({
      'dates': days.isNotEmpty
          ? (days.keys.toList()..sort((a, b) => b.compareTo(a)))
          : day == null
          ? []
          : [day!.date],
    });
  }

  @override
  Future<ChatLogDay> loadChatLogDay(
    String date, {
    required String token,
    String? sessionId,
    String? characterId,
  }) async {
    await historyGate?.future;
    return days[date] ?? day!;
  }

  @override
  Future<MobileActivationResult> activateMobile({required String token}) async {
    activations++;
    await gate?.future;
    if (offline) throw const BackendException('offline');
    return const MobileActivationResult(ok: true, active: true);
  }

  @override
  Future<MobileActivationResult> deactivateMobile({
    required String token,
  }) async => const MobileActivationResult(ok: true, active: false);
  @override
  Future<MobilePollResult> pollMobile({
    required String token,
    int limit = 20,
    int? after,
    int waitSeconds = 0,
  }) async {
    wait = waitSeconds;
    final fail = pollFailure;
    await pollGate?.future;
    if (fail) throw const BackendException('old poll failure');
    return MobilePollResult(ok: true, active: true, messages: pollMessages);
  }

  @override
  Future<BackendChatResponse> sendChat(
    String message, {
    required String token,
    ReplyTarget? replyTo,
    String? sessionId,
    String? voiceReceipt,
    String? requestId,
  }) async {
    chats++;
    sentReplyTargets.add(replyTo);
    sentSessionIds.add(sessionId);
    sentRequestIds.add(requestId);
    sentVoiceReceipts.add(voiceReceipt);
    await sendGate?.future;
    if (sessionMisses > 0) {
      sessionMisses -= 1;
      throw const BackendException('session_not_found', statusCode: 404);
    }
    final key = requestId?.trim();
    if (key != null && key.isNotEmpty && _completedChats.containsKey(key)) {
      return _completedChats[key]!;
    }
    if (networkDown) throw const BackendException('timeout');
    if (authRejected) {
      throw const BackendException('forbidden', statusCode: 403);
    }
    if (rejectionStatus != null) {
      throw BackendException('rejected', statusCode: rejectionStatus);
    }
    if (offline) throw const BackendException('offline', statusCode: 500);
    chatExecutions++;
    final response = BackendChatResponse(
      state: interrupted ? 'interrupted' : null,
      reply: interrupted ? '' : 'echo:$message',
      emotion: 'neutral',
      displayText: replyDisplayText,
      msgId: 'msg-$chatExecutions',
      turnId: omitTurnId ? null : 'turn-$chatExecutions',
    );
    if (key != null && key.isNotEmpty) {
      _completedChats[key] = response;
    }
    if (dropCompletedResponse) {
      dropCompletedResponse = false;
      throw const BackendException('offline');
    }
    return response;
  }

  @override
  Future<BackendChatResponse> uploadFiles({
    required List<PickedUploadFile> files,
    required String token,
    String message = '',
    String channel = 'mobile',
    String? sessionId,
    String? requestId,
  }) async {
    uploads++;
    if (authRejected) {
      throw const BackendException('forbidden', statusCode: 403);
    }
    uploaded = files;
    caption = message;
    uploadedRequestIds.add(requestId);
    final key = requestId?.trim();
    if (key != null && key.isNotEmpty && _completedUploads.containsKey(key)) {
      return _completedUploads[key]!;
    }
    if (offline) throw const BackendException('offline', statusCode: 500);
    uploadExecutions++;
    const response = BackendChatResponse(reply: '', emotion: 'neutral');
    if (key != null && key.isNotEmpty) {
      _completedUploads[key] = response;
    }
    if (dropCompletedResponse) {
      dropCompletedResponse = false;
      throw const BackendException('offline');
    }
    return response;
  }

  @override
  Future<Uint8List> downloadChatMedia(
    String sha256, {
    required String token,
    Duration timeout = const Duration(seconds: 30),
    String? sessionId,
  }) async {
    mediaDownloads += 1;
    await mediaGate?.future;
    final bytes = mediaBytes;
    if (bytes == null) {
      throw const BackendException('媒体文件已不可恢复', statusCode: 410);
    }
    return bytes;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Settings settings;
  late _Backend backend;
  late ChatController controller;
  late String character;
  ChatController buildController({
    Stream<void>? networkChanges,
    Duration waitTimeout = const Duration(seconds: 120),
    Duration attemptTimeout = const Duration(seconds: 120),
    Future<void> Function()? beforeGrant,
  }) => ChatController(
    networkChanges: networkChanges,
    localWaitTimeout: waitTimeout,
    outgoingAttemptTimeout: attemptTimeout,
    backend: () => backend,
    token: () => 'test-token',
    settings: SettingsStore(settings),
    relay: RelayStatusService(settings),
    deliveryOrigin: () => 'http://127.0.0.1:8080',
    deliveryOwner: () => 'owner',
    deliveryCharId: () => character,
    resolvePresenceSession:
        ({required String charId, bool force = false}) async {
          await beforeGrant?.call();
          return PresenceSessionGrant(
            sessionId: 'sess-$charId',
            charId: charId,
            ownerId: 'owner',
            domain: 'reality',
          );
        },
  );

  setUp(() {
    settings = _Settings();
    backend = _Backend(settings);
    character = 'char-a';
    controller = buildController();
  });
  tearDown(() => controller.dispose());

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  testWidgets('first chat reports missing owner without dispatch or replay', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    controller.dispose();
    controller = ChatController(
      backend: () => backend,
      token: () => 'test-token',
      settings: SettingsStore(settings),
      relay: RelayStatusService(settings),
      deliveryOrigin: () => 'http://127.0.0.1:8080',
      deliveryOwner: () => 'owner',
      deliveryCharId: () => character,
      resolvePresenceSession:
          ({required String charId, bool force = false}) async => null,
      presenceBindError: () => 'owner_scope_unavailable',
    );
    backend.offline = false;
    await controller.start();
    await controller.send('你好');
    await tester.pump();
    controller.pausePolling();
    expect(backend.chats, 0);
    expect(controller.pendingOutgoing, hasLength(1));
    expect(
      controller.pendingOutgoing.single.state,
      OutboxState.retryableFailed,
    );
    expect(controller.backendError, 'owner_scope_unavailable');
    for (final lang in ['zh', 'en']) {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatConnectionBanner(
              c: YxPalette.dark,
              controller: controller,
              onDetails: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l = tester.element(find.byType(ChatConnectionBanner)).l10n;
      expect(find.text(l.chatConnectionBannerOffline), findsNothing);
      final message = localizeSessionScopeError(l, 'owner_scope_unavailable');
      expect(message, contains(lang == 'zh' ? '管理员' : 'admin'));
      expect(find.text(message), findsOneWidget);
      final details = showChatDeliveryDetails(
        tester.element(find.byType(ChatConnectionBanner)),
        controller,
      );
      await tester.pumpAndSettle();
      expect(find.text(message), findsNWidgets(2));
      expect(find.text(l.chatConnectionUnstable), findsNothing);
      Navigator.pop(tester.element(find.byType(BottomSheet)));
      await tester.pumpAndSettle();
      await details;
      expect(tester.takeException(), isNull);
    }
    expect(backend.chats, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('69: ready sends need no scheduling timer within 10ms', (
    tester,
  ) async {
    controller.dispose();
    controller = buildController();
    backend.offline = false;
    backend.gate = Completer<void>();
    final starting = controller.start();
    await tester.pump();
    await controller.send('first\nsecond\nthird');
    await tester.pump(const Duration(milliseconds: 9));
    expect(backend.chats, 1);
    expect(controller.runtime.session.playingSegments, isTrue);
    expect(controller.himTyping, isTrue);
    await controller.send('next input');
    await tester.pump();
    expect(
      backend.chats,
      2,
      reason: 'Activation and reveal must not add a send scheduling timer',
    );
    backend.gate!.complete();
    await tester.pump();
    unawaited(starting);
    controller.pausePolling();
    controller.skipReveal();
    await tester.pump(const Duration(seconds: 6));
  });
  test('69: reply animation does not delay the next HTTP send', () async {
    backend.offline = false;
    await controller.start();
    await controller.send('first\nsecond\nthird');
    await settle();
    expect(backend.chats, 1);
    expect(controller.runtime.session.playingSegments, isTrue);
    expect(controller.himTyping, isTrue);
    await controller.send('next input');
    await settle();
    expect(backend.chats, 2, reason: 'Sending must not await reveal timers');
    controller.skipReveal();
    await settle();
    final replies = controller.sent
        .where((row) => row.role == 'him')
        .map((row) => row.text);
    expect(replies, ['echo:first', 'second', 'third', 'echo:next input']);
  });

  test('69: sending bypasses refresh waiting for an idle live poll', () async {
    backend.offline = false;
    await controller.start();
    backend.pollGate = Completer<void>();

    final livePoll = controller.pollIfBackgroundUnavailable();
    await settle();
    expect(backend.wait, 25);
    var refreshed = false;
    final refresh = controller.refreshConnection().then(
      (_) => refreshed = true,
    );
    await controller.send('after refresh');
    await settle();
    try {
      expect(refreshed, isFalse);
      expect(backend.chats, 1);
    } finally {
      final pending = backend.pollGate;
      backend.pollGate = null;
      if (pending != null && !pending.isCompleted) pending.complete();
      await livePoll;
      await refresh;
      await settle();
    }
  });
  test(
    'persisted queued voice stays in A and resumes with a fresh A grant',
    () async {
      // Covers a receipt already committed before a Session/character change.
      final store = MobileOutboxStore(
        settings.loadChatOutbox,
        settings.saveChatOutbox,
      );
      await store.enqueue(
        (sequence) => OutboxEntry(
          requestId: 'queued_voice_fixture',
          scope: jsonEncode([
            'http://127.0.0.1:8080',
            'owner',
            'char-a',
            'reality',
            'mobile',
          ]),
          sequence: sequence,
          createdAt: DateTime.now(),
          text: 'queued transcript',
          voiceReceipt: 'voice_fixture',
        ),
      );
      controller.dispose();
      character = 'char-b';
      controller = buildController();
      backend.offline = false;
      await controller.start();
      await settle();
      expect(backend.chats, 0);
      expect(
        controller.sent.where((m) => m.text == 'queued transcript'),
        isEmpty,
      );
      character = 'char-a';
      await controller.resetForConnectionChange();
      await settle();
      expect(backend.sentSessionIds, ['sess-char-a']);
      expect(backend.sentRequestIds, ['queued_voice_fixture']);
      expect(backend.sentVoiceReceipts, ['voice_fixture']);
      expect(
        controller.sent.where((m) => m.text == 'queued transcript'),
        hasLength(1),
      );
      await controller.resetForConnectionChange();
      await settle();
      expect(backend.chatExecutions, 1);
      expect(backend.chats, 1);
    },
  );

  test(
    'deleted remote round removes an unknown request-only local bubble',
    () async {
      backend.offline = false;
      controller.sent.add(
        ChatMessage(
          role: 'you',
          text: 'already deleted',
          time: '12:00',
          requestId: 'deleted_request',
          uncertainSince: DateTime.now(),
        ),
      );
      controller.sent.add(
        ChatMessage(
          role: 'you',
          text: 'other question',
          time: '12:01',
          requestId: 'other_request',
          uncertainSince: DateTime.now(),
        ),
      );
      backend.controlState = {
        'revision': 1,
        'executions': [],
        'visibility': [],
        'withdrawn_requests': ['deleted_request'],
      };
      controller.conversationControl.start();
      await controller.conversationControl.sync();
      await settle();
      expect(controller.sent.map((row) => row.text), ['other question']);
      expect(backend.chats, 0);
    },
  );

  test(
    'stopped terminal reconciles an unknown local request without replay',
    () async {
      backend.offline = false;
      controller.sent.add(
        ChatMessage(
          role: 'you',
          text: 'fixture question',
          time: '12:00',
          requestId: 'stopped_request',
          uncertainSince: DateTime.now(),
        ),
      );
      backend.controlState = {
        'revision': 1,
        'executions': [],
        'visibility': [],
        'recent_terminal': [
          {
            'request_id': 'stopped_request',
            'state': 'stopped',
            'turn_id': 'stopped_turn',
          },
        ],
      };
      controller.conversationControl.start();
      await controller.conversationControl.sync();
      await settle();
      expect(controller.sent.single.uncertain, isFalse);
      expect(controller.sent.single.turnId, 'stopped_turn');
      expect(backend.chats, 0);
    },
  );

  test(
    'restoring on another device refreshes an already loaded older day',
    () async {
      backend.offline = false;
      final recent = List.generate(
        10,
        (i) => {
          'time': '12:00',
          'user': 'question $i',
          'assistant': 'answer $i',
          'turn_id': 'recent_$i',
        },
      );
      backend.days['2026-11-27'] = ChatLogDay.fromJson({
        'date': '2026-11-27',
        'entries': recent,
      });
      backend.days['2026-11-26'] = ChatLogDay.fromJson({
        'date': '2026-11-26',
        'entries': [
          {
            'time': '10:00',
            'user': 'old kept',
            'assistant': 'kept answer',
            'turn_id': 'kept',
          },
        ],
      });
      controller.conversationControl.start();
      await controller.conversationControl.sync();
      await controller.loadHistory();
      await controller.loadOlderHistory();
      expect(controller.history.any((row) => row.turnId == 'kept'), isTrue);
      backend.days['2026-11-26'] = ChatLogDay.fromJson({
        'date': '2026-11-26',
        'entries': [
          {
            'time': '09:00',
            'user': 'restored question',
            'assistant': 'restored answer',
            'turn_id': 'restored',
          },
          {
            'time': '10:00',
            'user': 'old kept',
            'assistant': 'kept answer',
            'turn_id': 'kept',
          },
        ],
      });
      backend.controlState = {
        'revision': 2,
        'executions': [],
        'visibility': [
          {'turn_id': 'restored', 'hidden': 0, 'revision': 2},
        ],
      };
      await controller.conversationControl.sync();
      await settle();
      expect(
        controller.history
            .where((row) => row.role == 'him' && row.turnId == 'restored')
            .map((row) => row.text),
        ['restored answer'],
      );
      expect(controller.history.any((row) => row.turnId == 'kept'), isTrue);
    },
  );

  test(
    '59: restored unknown never flashes before or after delayed history',
    () async {
      await controller.send('old unconfirmed');
      await settle();
      final request = controller.pendingOutgoing.single.requestId;
      expect(
        controller.pendingOutgoing.single.state,
        OutboxState.outcomeUnknown,
      );
      controller.dispose();
      controller = buildController();
      backend.offline = false;
      backend.historyGate = Completer<void>();
      backend.day = ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {
            'time': '03:44',
            'user': 'old unconfirmed',
            'assistant': '',
            'request_id': request,
          },
          {
            'time': '16:38',
            'user': 'latest question',
            'assistant': 'latest real reply',
            'request_id': 'new-request',
          },
        ],
      });
      final frames = <List<String>>[];
      controller.addListener(
        () => frames.add(
          [
            ...controller.history,
            ...controller.sent,
          ].map((m) => m.text).toList(),
        ),
      );
      final starting = controller.start();
      await settle();
      expect(controller.pendingOutgoing.single.requestId, request);
      expect(controller.sent, isEmpty, reason: 'No stale-only startup frame');
      expect(controller.history, isEmpty);
      backend.historyGate!.complete();
      await starting;
      await settle();
      expect(frames.any((frame) => frame.contains('old unconfirmed')), isFalse);
      expect(
        controller.history.map((m) => m.text),
        contains('latest real reply'),
      );
      expect(
        controller.pendingOutgoing.single.state,
        OutboxState.outcomeUnknown,
      );
      final calls = backend.chats;
      final diagnostic = controller.messageForOutgoing(request)!;
      expect(diagnostic.uncertain, isTrue);
      expect(diagnostic.text, 'old unconfirmed');
      expect(controller.sent, isEmpty);
      await controller.refreshConnection();
      await settle();
      expect(frames.any((frame) => frame.contains('old unconfirmed')), isFalse);
      expect(backend.chats, calls);
      backend.day = ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {
            'time': '03:44',
            'user': 'old unconfirmed',
            'assistant': 'late real reply',
            'request_id': request,
          },
        ],
      });
      await controller.loadHistory(reconcileLocal: true);
      await settle();
      expect(
        controller.history.map((m) => m.text),
        containsAll(['old unconfirmed', 'late real reply']),
      );
      expect(controller.pendingOutgoing, isEmpty);
    },
  );

  test(
    '59: offline restart keeps unknown diagnostic actions without a bubble',
    () async {
      await controller.send('offline unknown');
      await settle();
      final request = controller.pendingOutgoing.single.requestId;
      controller.dispose();
      controller = buildController();
      final frames = <List<String>>[];
      controller.addListener(
        () => frames.add(
          [
            ...controller.history,
            ...controller.sent,
          ].map((m) => m.text).toList(),
        ),
      );
      await controller.start();
      await settle();
      expect(frames.every((frame) => frame.isEmpty), isTrue);
      expect(
        controller.pendingOutgoing.single.state,
        OutboxState.outcomeUnknown,
      );
      final calls = backend.chats;
      await controller.skipOutgoing(controller.messageForOutgoing(request)!);
      await settle();
      expect(controller.pendingOutgoing.single.state, OutboxState.skipped);
      expect(controller.sent, isEmpty);
      await controller.removeFromOutbox(
        controller.messageForOutgoing(request)!,
      );
      await settle();
      expect(controller.pendingOutgoing, isEmpty);
      expect(controller.messageForOutgoing(request), isNull);
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {'time': '08:52', 'user': 'offline unknown', 'request_id': request},
        ],
      });
      controller.dispose();
      controller = buildController();
      await controller.start();
      await settle();
      expect(controller.timeline, isEmpty);
      expect(backend.chats, calls);
    },
  );

  test(
    '57: waiting starts while session preparation still holds the queue',
    () async {
      backend.offline = false;
      backend.gate = Completer<void>();
      final grantGate = Completer<void>();
      controller.dispose();
      controller = buildController(beforeGrant: () => grantGate.future);
      final starting = controller.start();
      await settle();
      await controller.send('queued now');
      await settle();
      expect(backend.chats, 0);
      expect(controller.himTyping, isTrue);
      final queued = controller.sent.singleWhere((m) => m.role == 'you');
      await controller.cancelQueuedMessage(queued);
      await settle();
      expect(controller.himTyping, isFalse);
      backend.gate!.complete();
      grantGate.complete();
      await starting;
      await settle();
      expect(backend.chats, 0);
    },
  );

  test(
    'interrupted send without a reply remains removable after refresh',
    () async {
      backend.offline = false;
      backend.omitTurnId = backend.interrupted = true;
      await controller.start();
      await settle();
      await controller.send('interrupted send');
      await settle();
      await controller.refreshConnection();
      await settle();
      final old = controller.timeline.firstWhere((m) => m.role == 'you');
      expect(old.unanswered, isTrue);
      await controller.hideUnanswered(old);
      expect(controller.timeline.where((m) => m.role == 'you'), isEmpty);
      expect(backend.chats, 1);
    },
  );

  test(
    'unanswered history stays in place, hides locally and allows a late reply',
    () async {
      backend.offline = false;
      ChatLogDay day({bool answered = false}) => ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {'time': '20:18', 'assistant': 'latest'},
          {
            'time': '08:52',
            'user': 'old',
            'request_id': 'interrupted',
            if (answered) 'assistant': 'late reply',
            if (answered) 'turn_id': 'late-turn',
          },
          {'time': '13:19', 'user': 'another'},
        ],
      });
      backend.day = day();
      await controller.start();
      await settle();
      expect(controller.timeline.map((m) => m.text), [
        'old',
        'another',
        'latest',
      ]);
      final old = controller.timeline.first;
      expect(old.unanswered, isTrue);
      expect(old.timestamp.hour, 8);
      await controller.hideUnanswered(old);
      expect(controller.timeline.map((m) => m.text), ['another', 'latest']);
      controller.dispose();
      controller = buildController();
      await controller.start();
      await settle();
      expect(controller.timeline.map((m) => m.text), ['another', 'latest']);
      backend.day = day(answered: true);
      await controller.refreshConnection();
      await settle();
      expect(controller.timeline.first.unanswered, isFalse);
      expect(controller.timeline.any((m) => m.text == 'late reply'), isTrue);
    },
  );

  test(
    '58: legacy user-only history never returns as a normal bubble',
    () async {
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {
            'time': '03:44',
            'user': 'old draft\n> speaker:user turn_id:old',
            'assistant': '',
          },
          {'time': '12:00', 'user': 'normal unanswered', 'assistant': ''},
          {
            'time': '12:01',
            'user': 'confirmed\n> speaker:user turn_id:ok',
            'assistant': 'reply',
          },
          {
            'time': '12:02',
            'user': 'identified\n> speaker:user turn_id:pending',
            'assistant': '',
            'request_id': 'pending',
          },
          {
            'time': '12:03',
            'user': 'ordinary quote\n> speaker:user\nmore',
            'assistant': '',
          },
        ],
      });
      await controller.start();
      await settle();
      expect(
        controller.history.where((m) => m.role == 'you').map((m) => m.text),
        [
          'normal unanswered',
          'confirmed',
          'identified',
          'ordinary quote\n> speaker:user\nmore',
        ],
      );
      await controller.refreshConnection();
      await settle();
      expect(controller.history.any((m) => m.text == 'old draft'), isFalse);
      controller.dispose();
      controller = buildController();
      await controller.start();
      await settle();
      expect(controller.history.any((m) => m.text == 'old draft'), isFalse);
      expect(backend.chats, 0);
    },
  );

  test(
    '57: failed rows stay hidden across refresh and restart, late confirmed replies survive',
    () async {
      backend.offline = false;
      backend.rejectionStatus = 422;
      await controller.send('failed draft');
      await settle();
      expect(
        controller.sent.singleWhere((m) => m.role == 'you').failed,
        isTrue,
      );
      final failedRequest = controller.sent
          .singleWhere((m) => m.role == 'you')
          .requestId!;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {
            'time': '12:00',
            'user': 'failed draft\n>speaker:user turn_id:fixture-turn\n',
            'assistant': '',
            'request_id': failedRequest,
          },
        ],
      });
      await controller.refreshConnection();
      await settle();
      expect(
        [
          ...controller.sent,
          ...controller.history,
        ].where((m) => m.role == 'you'),
        isEmpty,
      );
      final before = backend.chats;
      controller.dispose();
      controller = buildController();
      await controller.start();
      await settle();
      expect(
        [
          ...controller.sent,
          ...controller.history,
        ].where((m) => m.role == 'you'),
        isEmpty,
      );
      expect(backend.chats, before);
      backend.day = ChatLogDay.fromJson({
        'date': '2026-11-15',
        'entries': [
          {
            'time': '12:00',
            'user': 'failed draft',
            'assistant': 'confirmed late reply',
            'request_id': failedRequest,
            'turn_id': 'fixture-turn',
          },
        ],
      });
      await controller.loadHistory(reconcileLocal: true);
      await settle();
      expect(
        controller.history.where((m) => m.role == 'him').single.text,
        'confirmed late reply',
      );
      expect(
        controller.history.where((m) => m.role == 'you').single.text,
        'failed draft',
      );
      backend.rejectionStatus = null;
      await controller.send('failed draft');
      await settle();
      expect(backend.chats, before + 1);
      expect(backend.sentRequestIds.last, isNot(failedRequest));
    },
  );

  testWidgets(
    '80: admitted A allows B before 60s, without settling A or B early',
    (tester) async {
      controller.dispose();
      controller = buildController();
      controller.clock = tester.binding.clock.now;
      backend.offline = false;
      controller.conversationControl.start();
      await tester.pump();
      final a = Completer<void>();
      final b = Completer<void>();
      backend.sendGate = a;
      await controller.send('first');
      await tester.pump();
      final first = backend.sentRequestIds.single;
      backend.sendGate = b;
      await controller.send('second');
      await tester.pump();
      Future<void> report(String? id) async {
        backend.controlState = {
          'revision': 3,
          'history_revision': 0,
          'visibility': [],
          'executions': [
            {'execution_id': 'exec-a', 'request_id': id, 'state': 'running'},
          ],
        };
        await controller.conversationControl.sync();
        await tester.pump();
      }

      await report('unrelated');
      expect(backend.chats, 1);
      await report(first);
      expect(backend.chats, 2);
      final second = backend.sentRequestIds.last;
      expect(second, isNot(first));
      await report(first);
      await tester.pump(const Duration(seconds: 65));
      expect(controller.pendingOutgoing.map((r) => r.state),
          [OutboxState.sending, OutboxState.sending]);
      a.complete();
      await tester.pump();
      expect(controller.sending, isTrue);
      expect(controller.pendingOutgoing.single.requestId, second);
      b.complete();
      await tester.pump();
      expect(controller.sending, isFalse);
      expect(controller.pendingOutgoing, isEmpty);
      expect(backend.sentRequestIds, [first, second]);
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  test('80: each follow-up waits for its own admission, replies can race', () async {
    backend.offline = false;
    controller.conversationControl.start();
    final gates = List.generate(3, (_) => Completer<void>());
    Future<void> report(String? id, String state) async {
      backend.controlState = {
        'revision': 4,
        'history_revision': 0,
        'visibility': [],
        'executions': [
          {'execution_id': 'exec-$id', 'request_id': id, 'state': state},
        ],
      };
      await controller.conversationControl.sync();
      await settle();
    }

    backend.sendGate = gates.first;
    await controller.send('first');
    await settle();
    final first = backend.sentRequestIds.single;
    backend.sendGate = gates[1];
    await report(first, 'running');
    await controller.send('second');
    await controller.send('third');
    await settle();
    expect(backend.chats, 2);
    final second = backend.sentRequestIds.last;
    backend.sendGate = gates.last;
    await report(first, 'committing');
    expect(backend.chats, 2);
    await report(second, 'queued');
    expect(backend.chats, 3);
    expect(backend.sentRequestIds.toSet(), hasLength(3));
    for (final gate in gates.reversed) {
      gate.complete();
      await settle();
      expect(controller.sending, gate != gates.first);
    }
    expect(controller.pendingOutgoing, isEmpty);
    expect(backend.chats, 3);
    for (final text in ['first', 'second', 'third']) {
      expect(controller.sent.where((m) => m.text == 'echo:$text'), hasLength(1));
    }
  });

  testWidgets(
    '55: queued B expires at 60s while sent A still waits; fresh C drains',
    (tester) async {
      controller.dispose();
      controller = buildController();
      backend.offline = false;
      backend.sendGate = Completer<void>();
      controller.clock = tester.binding.clock.now;
      await controller.send('A');
      await tester.pump();
      await controller.send('B');
      await tester.pump();
      expect(backend.chats, 1);
      await tester.pump(const Duration(seconds: 59));
      expect(controller.pendingOutgoing.last.state, OutboxState.queued);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(controller.pendingOutgoing.first.state, OutboxState.sending);
      expect(controller.pendingOutgoing.last.state, OutboxState.expired);
      expect(controller.sent.singleWhere((m) => m.text == 'B').failed, isTrue);
      expect(backend.chats, 1);
      backend.sendGate!.complete();
      await tester.pump();
      await controller.send('C');
      await tester.pump();
      expect(backend.chats, 2);
      expect(controller.pendingOutgoing.single.state, OutboxState.expired);
      expect(
        controller.sent.where((m) => m.role == 'him').map((m) => m.text),
        containsAll(['echo:A', 'echo:C']),
      );
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  testWidgets(
    '55: expiry during session preparation frees slot and late grant never sends',
    (tester) async {
      controller.dispose();
      final gate = Completer<void>();
      controller = buildController(beforeGrant: () => gate.future);
      controller.clock = tester.binding.clock.now;
      backend.offline = false;
      await controller.send('not dispatched');
      await tester.pump();
      expect(backend.chats, 0);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(controller.pendingOutgoing.single.state, OutboxState.expired);
      expect(controller.sending, isFalse);
      gate.complete();
      await tester.pump();
      expect(backend.chats, 0);
      final old = controller.sent.singleWhere((m) => m.role == 'you');
      controller.retryMessage(old);
      await tester.pump();
      expect(backend.chats, 1);
      expect(controller.pendingOutgoing, isEmpty);
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  testWidgets(
    '55: queued cancel persists and cannot cancel an already dispatched message',
    (tester) async {
      controller.dispose();
      controller = buildController();
      controller.clock = tester.binding.clock.now;
      backend.offline = false;
      backend.sendGate = Completer<void>();
      await controller.send('sent A');
      await tester.pump();
      await controller.send('cancel B');
      await tester.pump();
      final a = controller.sent.singleWhere((m) => m.text == 'sent A');
      final b = controller.sent.singleWhere((m) => m.text == 'cancel B');
      expect(controller.canCancelMessage(a), isFalse);
      expect(controller.canCancelMessage(b), isTrue);
      await controller.cancelQueuedMessage(a);
      await controller.cancelQueuedMessage(b);
      await controller.cancelQueuedMessage(b);
      await tester.pump();
      expect(controller.pendingOutgoing.last.state, OutboxState.cancelled);
      backend.sendGate!.complete();
      await tester.pump();
      controller.dispose();
      controller = buildController();
      controller.clock = tester.binding.clock.now;
      await controller.start();
      await tester.pump();
      expect(backend.chats, 1);
      expect(controller.pendingOutgoing.single.state, OutboxState.cancelled);
      expect(controller.sent.where((m) => m.text == 'cancel B'), isEmpty);
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  testWidgets(
    '55: cancelling a pending session bind releases it without a late send',
    (tester) async {
      controller.dispose();
      final gate = Completer<void>();
      controller = buildController(beforeGrant: () => gate.future);
      controller.clock = tester.binding.clock.now;
      backend.offline = false;
      await controller.send('cancel before send');
      await tester.pump();
      await controller.cancelQueuedMessage(
        controller.sent.singleWhere((m) => m.role == 'you'),
      );
      await tester.pump();
      expect(controller.sending, isFalse);
      expect(controller.pendingOutgoing.single.state, OutboxState.cancelled);
      gate.complete();
      await tester.pump();
      expect(backend.chats, 0);
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  testWidgets(
    '57: legacy expired queue stays hidden on restart and new input still sends',
    (tester) async {
      controller.dispose();
      controller = buildController();
      controller.clock = tester.binding.clock.now;
      backend.offline = false;
      backend.sendGate = Completer<void>();
      await controller.send('A');
      await tester.pump();
      await controller.send('old B');
      await tester.pump();
      controller.dispose();
      backend.sendGate!.complete();
      controller = buildController();
      controller.clock = () =>
          tester.binding.clock.now().add(const Duration(minutes: 2));
      await controller.start();
      await tester.pump();
      expect(backend.chats, 1);
      expect(controller.sent.where((m) => m.text == 'old B'), isEmpty);
      expect(
        controller.pendingOutgoing.singleWhere((m) => m.text == 'old B').state,
        OutboxState.expired,
      );
      await controller.send('fresh B');
      await tester.pump();
      expect(backend.chats, 2);
      expect(
        controller.pendingOutgoing.where((r) => r.text == 'fresh B'),
        isEmpty,
      );
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  testWidgets(
    '55: retry behind a sent message updates the visible queue immediately',
    (tester) async {
      controller.dispose();
      controller = buildController();
      controller.clock = tester.binding.clock.now;
      backend.offline = false;
      backend.sendGate = Completer<void>();
      await controller.send('A');
      await tester.pump();
      await controller.send('B');
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));
      final b = controller.sent.singleWhere((m) => m.text == 'B');
      expect(controller.deliveryState(b), OutboxState.expired);
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.retryMessage(b);
      await tester.pump();
      expect(controller.deliveryState(b), OutboxState.queued);
      expect(notifications, greaterThan(0));
      expect(backend.chats, 1);
      backend.sendGate!.complete();
      await tester.pump();
      expect(backend.chats, 2);
      controller.dispose();
      await tester.pump();
      controller = buildController();
    },
  );

  test('52-A1 B1 B2: send follows, bounded wait never resends', () async {
    controller.dispose();
    controller = buildController(
      waitTimeout: const Duration(milliseconds: 200),
    );
    backend.offline = false;
    backend.sendGate = Completer<void>();
    controller.scrollController.stopFollowing();
    await controller.send('wait');
    await settle();
    expect(controller.scrollController.following, isTrue);
    expect(controller.himTyping, isTrue);
    expect(backend.chats, 1);
    // History hydration may relocate the pending bubble while HTTP is in flight.
    final user = controller.sent.singleWhere((m) => m.role == 'you');
    controller.sent.remove(user);
    controller.history.add(user);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(controller.himTyping, isFalse);
    expect(
      controller.history.singleWhere((m) => m.role == 'you').uncertain,
      isTrue,
    );
    expect(backend.chats, 1);
    backend.sendGate!.complete();
    await settle();
    expect(controller.himTyping, isFalse);
    expect(backend.chats, 1);
  });

  test(
    '73: background query releases sending and synchronizes without a new message',
    () async {
      backend.offline = false;
      final aGate = Completer<void>();
      backend.sendGate = aGate;
      await controller.start();
      final clock = Stopwatch()..start();
      final saving = controller.send('A');
      final elapsed = clock.elapsedMicroseconds;
      expect(controller.sent.where((m) => m.text == 'A'), hasLength(1));
      debugPrint('73 synchronous optimistic send: ${elapsed}us');
      await saving;
      await settle();
      final id = backend.sentRequestIds.single;
      backend.controlState = {
        'revision': 2,
        'history_revision': 1,
        'visibility': [],
        'executions': [
          {
            'execution_id': 'first',
            'request_id': id,
            'turn_id': 'query_first',
            'state': 'running',
            'background': true,
          },
        ],
      };
      await controller.conversationControl.sync();
      await settle();
      expect(controller.sending, isFalse);
      expect(controller.himTyping, isFalse);
      final bGate = Completer<void>();
      backend.sendGate = bGate;
      await controller.send('B');
      await settle();
      expect(backend.chats, 2);
      expect(controller.himTyping, isTrue);
      bGate.complete();
      await settle();
      final reads = backend.historyReads;
      backend.controlState = {
        'revision': 3,
        'history_revision': 2,
        'visibility': [],
        'executions': [],
        'recent_results': [
          {'request_id': id, 'turn_id': 'query_first', 'state': 'completed'},
        ],
      };
      await controller.conversationControl.sync();
      await settle();
      expect(backend.historyReads, greaterThan(reads));
      aGate.complete();
      await settle();
      expect(
        backend.sentRequestIds.where((request) => request == id),
        hasLength(1),
      );
      expect(controller.pendingOutgoing, isEmpty);
      expect(controller.sent.where((m) => m.text == 'echo:A'), hasLength(1));
    },
  );

  test('54: expired A releases B and late A does not end B waiting', () async {
    controller.dispose();
    controller = buildController(
      attemptTimeout: const Duration(milliseconds: 300),
    );
    backend.offline = false;
    final aGate = Completer<void>();
    final bGate = Completer<void>();
    backend.sendGate = aGate;
    await controller.send('A');
    await settle();
    final a = controller.sent.singleWhere((m) => m.role == 'you');
    backend.sendGate = bGate;
    await controller.send('B');
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await settle();
    expect(backend.chats, 2);
    expect(controller.deliveryState(a), OutboxState.outcomeUnknown);
    expect(controller.sending, isTrue);
    expect(controller.himTyping, isTrue);
    aGate.complete();
    await settle();
    expect(controller.sending, isTrue);
    expect(controller.himTyping, isTrue);
    expect(controller.deliveryState(a), isNull);
    expect(controller.pendingOutgoing.single.text, 'B');
    expect(
      controller.sent.where((m) => m.role == 'him' && m.text == 'echo:A'),
      hasLength(1),
    );
    bGate.complete();
    await settle();
    expect(controller.pendingOutgoing, isEmpty);
    expect(controller.sending, isFalse);
    expect(
      backend.sentRequestIds.where((id) => id == a.requestId),
      hasLength(1),
    );
  });

  test('54: late A error cannot overwrite successful B', () async {
    controller.dispose();
    controller = buildController(
      attemptTimeout: const Duration(milliseconds: 120),
    );
    backend.offline = false;
    final gate = Completer<void>();
    backend.sendGate = gate;
    await controller.send('A');
    await settle();
    backend.sendGate = null;
    await controller.send('B');
    await Future<void>.delayed(const Duration(milliseconds: 170));
    await settle();
    backend.networkDown = true;
    gate.complete();
    await settle();
    expect(backend.chats, 2);
    final users = controller.sent.where((m) => m.role == 'you');
    expect(users.singleWhere((m) => m.text == 'A').uncertain, isTrue);
    final b = users.singleWhere((m) => m.text == 'B');
    expect(b.failed || b.uncertain, isFalse);
    expect(controller.sending, isFalse);
  });

  test(
    '54: expired A late success stays out of a new character scope',
    () async {
      controller.dispose();
      controller = buildController(
        attemptTimeout: const Duration(milliseconds: 100),
      );
      backend.offline = false;
      final gate = Completer<void>();
      backend.sendGate = gate;
      await controller.send('A');
      await settle();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      character = 'char-b';
      await controller.resetForConnectionChange(restart: false);
      backend.sendGate = null;
      await controller.send('B');
      await settle();
      gate.complete();
      await settle();
      expect(
        [
          ...controller.history,
          ...controller.sent,
        ].any((m) => m.text == 'A' || m.text == 'echo:A'),
        isFalse,
      );
      expect(controller.sent.any((m) => m.text == 'echo:B'), isTrue);
      expect(controller.pendingOutgoing, isEmpty);
    },
  );

  test('54: unknown check never replays A and new input still sends', () async {
    backend.offline = false;
    backend.dropCompletedResponse = true;
    await controller.send('A');
    await settle();
    final a = controller.sent.singleWhere((m) => m.role == 'you');
    controller.retryMessage(a);
    controller.retryMessage(a);
    await controller.send('B');
    await settle();
    expect(backend.chats, 2);
    expect(
      backend.sentRequestIds.where((id) => id == a.requestId),
      hasLength(1),
    );
    expect(controller.pendingOutgoing.single.requestId, a.requestId);
  });

  test(
    '54: expired session bind never dispatches its old input later',
    () async {
      controller.dispose();
      final gate = Completer<void>();
      var first = true;
      controller = buildController(
        attemptTimeout: const Duration(milliseconds: 100),
        beforeGrant: () async {
          if (first) {
            first = false;
            await gate.future;
          }
        },
      );
      backend.offline = false;
      await controller.send('A');
      await settle();
      final a = controller.sent.singleWhere((m) => m.role == 'you');
      await controller.send('B');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await settle();
      expect(backend.chats, 1);
      expect(controller.deliveryState(a), OutboxState.retryableFailed);
      gate.complete();
      await settle();
      expect(backend.chats, 1);
      expect(controller.sent.any((m) => m.text == 'echo:A'), isFalse);
      expect(controller.sent.any((m) => m.text == 'echo:B'), isTrue);
    },
  );

  test(
    '54: failed attachment does not block later text or lose its snapshot',
    () async {
      backend.offline = true;
      final bytes = Uint8List.fromList([1, 2, 3]);
      await controller.uploadFiles(
        [PickedUploadFile(name: 'photo.png', bytes: bytes)],
        preview: 'photo',
        message: 'caption',
      );
      await settle();
      backend.offline = false;
      await controller.send('next');
      await settle();
      expect(backend.chats, 1);
      final row = controller.pendingOutgoing.single;
      expect(row.state, OutboxState.outcomeUnknown);
      expect(row.files.single.bytes, bytes);
      expect(row.caption, 'caption');
      final a = controller.sent.singleWhere(
        (m) => m.role == 'you' && m.text == 'photo',
      );
      controller.retryMessage(a);
      await settle();
      expect(backend.uploads, 1);
    },
  );

  test(
    '54: disposed attempt cannot overwrite a replacement controller snapshot',
    () async {
      controller.dispose();
      controller = buildController(
        attemptTimeout: const Duration(milliseconds: 100),
      );
      backend.offline = false;
      final aGate = Completer<void>();
      backend.sendGate = aGate;
      await controller.send('A');
      await settle();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await settle();
      controller.dispose();
      controller = buildController();
      await controller.start();
      await settle();
      final bGate = Completer<void>();
      backend.sendGate = bGate;
      await controller.send('B');
      await settle();
      final snapshot = settings.outboxSnapshot;
      aGate.complete();
      await settle();
      expect(settings.outboxSnapshot, snapshot);
      expect(
        controller.pendingOutgoing.any(
          (r) => r.text == 'B' && r.state == OutboxState.sending,
        ),
        isTrue,
      );
      expect(controller.sent.any((m) => m.text == 'echo:A'), isFalse);
      bGate.complete();
      await settle();
      expect(controller.sent.any((m) => m.text == 'echo:B'), isTrue);
    },
  );

  test('52-B3: pause ends local wait without replay', () async {
    backend.offline = false;
    backend.sendGate = Completer<void>();
    await controller.send('pause');
    await settle();
    expect(controller.himTyping, isTrue);
    controller.pausePolling();
    expect(controller.himTyping, isFalse);
    expect(
      controller.sent.singleWhere((m) => m.role == 'you').uncertain,
      isTrue,
    );
    backend.sendGate!.complete();
    await settle();
    expect(controller.himTyping, isFalse);
    expect(backend.chats, 1);
  });

  test(
    'five queued inputs appear with distinct identities while A is in flight',
    () async {
      backend.offline = false;
      final gate = Completer<void>();
      backend.sendGate = gate;
      try {
        for (final text in ['A', 'same', 'same', 'same', 'E']) {
          await controller.send(text);
        }
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        final users = controller.sent.where((m) => m.role == 'you').toList();
        expect(users.map((m) => m.text), ['A', 'same', 'same', 'same', 'E']);
        expect(users.map((m) => m.requestId).toSet(), hasLength(5));
        expect(users.every((m) => m.requestId != null), isTrue);
        expect(backend.chats, 1);
      } finally {
        gate.complete();
        await settle();
      }
      expect(backend.sentRequestIds.toSet(), hasLength(5));
    },
  );

  test(
    'concurrent duplicate callbacks commit once; later intentional repeat commits again',
    () async {
      backend.offline = false;
      final gate = Completer<void>();
      backend.sendGate = gate;
      await Future.wait([controller.send('same'), controller.send('same')]);
      expect(controller.pendingOutgoing, hasLength(1));
      await controller.send('same');
      expect(controller.pendingOutgoing, hasLength(2));
      gate.complete();
      await settle();
      expect(backend.chatExecutions, 2);
      expect(backend.sentRequestIds.toSet(), hasLength(2));
    },
  );

  test(
    'explicit skip survives restart and permits successors without resending unknown',
    () async {
      backend.offline = false;
      backend.dropCompletedResponse = true;
      await controller.send('A');
      await settle();
      final a = controller.sent.singleWhere((m) => m.role == 'you');
      await controller.send('B');
      await settle();
      expect(backend.chats, 2);
      expect(
        controller.pendingOutgoing.single.state,
        OutboxState.outcomeUnknown,
      );
      await controller.skipOutgoing(a);
      await settle();
      expect(
        backend.sentRequestIds.where((id) => id == a.requestId),
        hasLength(1),
      );
      expect(backend.chatExecutions, 2);
      expect(controller.pendingOutgoing.single.state, OutboxState.skipped);
      controller.dispose();
      controller = buildController();
      await controller.start();
      await settle();
      expect(controller.pendingOutgoing.single.state, OutboxState.skipped);
      expect(backend.chats, 2);
      backend.pollMessages = [
        MobilePollMessage.fromJson({
          'id': 'late-A',
          'seq': 1,
          'content': 'late reply',
          'user_id': 'owner',
          'char_id': 'char-a',
          'request_id': a.requestId,
        }),
      ];
      await controller.pollMobile();
      await settle();
      expect(controller.pendingOutgoing, isEmpty);
      expect(backend.chats, 2);
    },
  );

  test(
    'payload rejection cannot be retried but does not block successors',
    () async {
      backend.offline = false;
      backend.rejectionStatus = 422;
      await controller.send('invalid');
      await settle();
      final message = controller.sent.singleWhere((m) => m.role == 'you');
      expect(controller.pendingOutgoing.single.statusCode, 422);
      backend.rejectionStatus = null;
      controller.retryMessage(message);
      await controller.send('next');
      await settle();
      expect(backend.chats, 2);
      expect(controller.pendingOutgoing, hasLength(1));
      expect(controller.canRetryMessage(message), isFalse);
      await controller.skipOutgoing(message);
      await settle();
      expect(backend.chats, 2);
    },
  );

  test(
    'restart drains legacy persisted successors without replaying the unknown head',
    () async {
      backend.offline = false;
      backend.dropCompletedResponse = true;
      await controller.send('A');
      await settle();
      final a = controller.pendingOutgoing.single;
      controller.dispose();
      final store = MobileOutboxStore(
        settings.loadChatOutbox,
        settings.saveChatOutbox,
      );
      for (final text in ['B', 'C']) {
        await store.enqueue(
          (sequence) => OutboxEntry(
            requestId: 'legacy-$text',
            scope: a.scope,
            sequence: sequence,
            createdAt: DateTime.now(),
            text: text,
          ),
        );
      }
      controller = buildController();
      await controller.start();
      await settle();
      expect(backend.sentRequestIds, [a.requestId, 'legacy-B', 'legacy-C']);
      expect(backend.chatExecutions, 3);
      expect(
        controller.pendingOutgoing.single.state,
        OutboxState.outcomeUnknown,
      );
      backend.pollMessages = [
        MobilePollMessage.fromJson({
          'id': 'late-A',
          'seq': 1,
          'content': 'echo:A',
          'user_id': 'owner',
          'char_id': 'char-a',
          'request_id': a.requestId,
        }),
      ];
      await controller.pollMobile();
      await controller.pollMobile();
      await settle();
      expect(controller.pendingOutgoing, isEmpty);
      expect(backend.chats, 3);
      expect(
        [
          ...controller.history,
          ...controller.sent,
        ].where((m) => m.role == 'him' && m.text == 'echo:A'),
        hasLength(1),
      );
    },
  );

  test('photo without a caption survives cold history and refresh', () async {
    backend.offline = false;
    final digest = 'a' * 64;
    backend.day = ChatLogDay.fromJson({
      'date': '2026-10-10',
      'entries': [
        {
          'time': '12:00',
          'turn_id': 'photo-turn',
          'request_id': 'mobile-photo',
          'user': '',
          'media_refs': [
            {
              'kind': 'image',
              'filename': 'photo.png',
              'sha256': digest,
              'availability': 'available',
            },
          ],
          'assistant': 'Let me take another look.',
        },
        {'time': '12:01', 'user': '', 'assistant': 'Another reply.'},
      ],
    });
    for (final refresh in [false, true]) {
      await controller.loadHistory(reconcileLocal: refresh);
      final photo = controller.history.singleWhere((m) => m.role == 'you');
      expect(photo.text, isEmpty);
      expect(photo.turnId, 'photo-turn');
      expect(photo.mediaRefs.single.sha256, digest);
      expect(controller.history.where((m) => m.role == 'him'), hasLength(2));
    }
  });

  test(
    'cold history and repeated refresh keep user lines and restore reply UI',
    () async {
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-10-10',
        'entries': [
          {
            'time': '12:00',
            'turn_id': 'reply-turn',
            'user':
                '用户引用回复：作者=角色，时间=2026-10-10T11:00:00+08:00，message_id=earlier:assistant，原文「<b>quoted</b>」：first\n\nsecond',
            'assistant': '<div><strong>answer</strong>\n<br>next</div>',
          },
          {
            'time': '12:01',
            'turn_id': 'plain-turn',
            'user': 'line one\n\nline two\nline three',
            'assistant': 'ok',
          },
        ],
      });
      await controller.loadHistory();
      for (var i = 0; i < 2; i++) {
        final users = controller.history.where((m) => m.role == 'you').toList();
        expect(users.length, 2);
        expect(users.first.text, 'first\n\nsecond');
        expect(users.first.quotedText, '<b>quoted</b>');
        expect(users.last.text, 'line one\n\nline two\nline three');
        expect(controller.history.where((m) => m.role == 'him').length, 2);
        await controller.loadHistory(reconcileLocal: true);
      }
    },
  );

  test(
    'network81 a changed route probes immediately before long polling',
    () async {
      controller.dispose();
      final changes = StreamController<void>.broadcast(sync: true);
      addTearDown(changes.close);
      controller = buildController(networkChanges: changes.stream);
      await controller.pollMobile();
      expect(backend.wait, 25);
      changes.add(null);
      await settle();
      expect(backend.wait, 0);
      expect(controller.mobileActive, isTrue);
      await controller.pollMobile();
      expect(backend.wait, 25);
    },
  );

  test(
    'network81 offline inbox recovers without waiting for a new message',
    () async {
      await controller.pollMobile();
      backend.pollFailure = true;
      await controller.pollMobile();
      expect(controller.mobileActive, isTrue);
      await controller.pollMobile();
      expect(controller.mobileActive, isFalse);
      backend.pollFailure = false;
      await controller.pollMobile();
      expect(backend.wait, 0);
      expect(controller.mobileActive, isTrue);
      expect(controller.mobileError, isNull);
      await controller.pollMobile();
      expect(backend.wait, 25);
    },
  );

  test(
    'old epoch poll failure cannot clear a new successful poll state',
    () async {
      backend.pollGate = Completer<void>();
      final oldGate = backend.pollGate!;
      backend.pollFailure = true;
      final oldPoll = controller.pollMobile();
      await Future<void>.delayed(Duration.zero);
      await controller.resetForConnectionChange(restart: false);
      backend.pollGate = null;
      backend.pollFailure = false;
      await controller.pollMobile();
      expect(controller.mobileActive, isTrue);
      oldGate.complete();
      await oldPoll;
      expect(controller.mobileActive, isTrue);
      expect(controller.mobileError, isNull);
    },
  );

  test(
    'unknown outcome remains visible after time passes without a receipt',
    () async {
      backend.networkDown = true;
      var now = DateTime(2026, 10, 7);
      controller.clock = () => now;
      await controller.send('offline');
      await settle();
      expect(
        controller.sent.singleWhere((m) => m.role == 'you').uncertain,
        isTrue,
      );
      now = now.add(const Duration(seconds: 1));
      await settle();
      expect(
        [
          ...controller.history,
          ...controller.sent,
        ].singleWhere((m) => m.role == 'you').uncertain,
        isTrue,
      );
    },
  );
  test(
    'running native service hands pending to foreground without notification tap',
    () async {
      settings.backgroundRunning = true;
      settings.pending = [
        const PendingMobileEnvelope(
          content: 'arrived while open',
          id: 'native-live',
          turnId: 'native-live',
          replayable: true,
          origin: 'http://127.0.0.1:8080',
          owner: 'owner',
          charId: 'char-a',
        ),
      ];
      await controller.pollIfBackgroundUnavailable();
      await controller.pollIfBackgroundUnavailable();
      expect(controller.sent.where((m) => m.role == 'him').map((m) => m.text), [
        'arrived while open',
      ]);
      expect(settings.consumeCalls, 2);
      expect(backend.wait, 25);
    },
  );
  test('delivered poll receipt wins over a later HTTP timeout', () async {
    backend.offline = false;
    backend.networkDown = true;
    backend.sendGate = Completer<void>();
    controller.send('accepted before timeout');
    await Future<void>.delayed(Duration.zero);
    final request = backend.sentRequestIds.single!;
    backend.pollMessages = [
      MobilePollMessage.fromJson({
        'id': 'accepted',
        'turn_id': 'accepted',
        'request_id': request,
        'content': 'delivered reply',
        'char_id': 'char-a',
        'user_id': 'owner',
        'seq': 1,
      }),
    ];
    await controller.pollMobile(animate: false);
    backend.sendGate!.complete();
    await settle();
    final user = [
      ...controller.sent,
      ...controller.history,
    ].singleWhere((m) => m.role == 'you');
    expect(user.failed, isFalse);
    expect(user.uncertain, isFalse);
  });
  test(
    'HTTP failure finds its user bubble after refresh moved it to history',
    () async {
      backend.offline = false;
      backend.sendGate = Completer<void>();
      controller.send('in flight during refresh');
      await Future<void>.delayed(Duration.zero);
      final request = backend.sentRequestIds.single!;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-10-08',
        'entries': [
          {
            'time': '12:00',
            'user': 'in flight during refresh',
            'assistant': '',
            'request_id': request,
          },
        ],
      });
      await controller.loadHistory(reconcileLocal: true);
      expect(
        controller.history.singleWhere((m) => m.role == 'you').requestId,
        request,
      );
      backend.authRejected = true;
      backend.sendGate!.complete();
      await settle();
      final user = [
        ...controller.sent,
        ...controller.history,
      ].singleWhere((m) => m.role == 'you');
      expect(user.failed, isTrue);
      backend.authRejected = false;
      backend.sendGate = null;
      controller.retryMessage(user);
      await settle();
      expect(backend.sentRequestIds.last, request);
      expect(backend.chats, 2);
    },
  );
  test(
    'native seen notification still replays its pending paragraphs exactly once',
    () async {
      backend.offline = false;
      settings.seen = ['background'];
      await controller.pollMobile();
      settings.pending = [
        const PendingMobileEnvelope(
          content: 'first\nsecond',
          displayText: '<hl>first</hl>\n<big>second</big>',
          id: 'background',
          turnId: 'background',
          replayable: true,
          origin: 'http://127.0.0.1:8080',
          owner: 'owner',
          charId: 'char-a',
        ),
      ];
      await controller.catchUpFromNotification();
      await controller.catchUpFromNotification();
      final rows = [
        ...controller.history,
        ...controller.sent,
      ].where((m) => m.role == 'him').toList();
      expect(rows.map((m) => m.text), ['first', 'second']);
      expect(rows.map((m) => m.displayText), [
        '<hl>first</hl>',
        '<big>second</big>',
      ]);
    },
  );

  test(
    'server epochs place user then tool then assistant within one minute',
    () async {
      backend.offline = false;
      final epoch = DateTime(2026, 9, 13, 12).millisecondsSinceEpoch / 1000;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-13',
        'entries': [
          {
            'time': '12:00',
            'ts': epoch + 10,
            'tool_activity': {
              'source': 'reality',
              'event_id': 'e1',
              'chain_id': 'c1',
              'char_id': 'char-a',
              'tool_name': 'get_time',
              'status': 'success',
            },
          },
          {
            'time': '12:00',
            'ts': epoch + 40,
            'user_ts': epoch + 1,
            'user': 'question',
            'assistant': 'answer',
            'turn_id': 't1',
          },
        ],
      });
      await controller.loadHistory();
      expect(controller.history.map((m) => m.role), [
        'you',
        'tool',
        'reasoning',
        'him',
      ]);
      expect(controller.history.last.text, 'answer');
    },
  );

  test(
    'quoting the third bubble freezes focus before history refresh',
    () async {
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-12-04',
        'entries': [
          {
            'time': '12:00',
            'turn_id': 'original',
            'assistant': 'same\nmiddle\nsame',
          },
        ],
      });
      await controller.loadHistory();
      final bubbles = controller.history.where((m) => m.role == 'him').toList();
      controller.setReplyTarget(bubbles[2]);
      controller.history.clear();
      controller.send('that one');
      await settle();
      final wire = backend.sentReplyTargets.single!.toJson();
      expect(wire['message_id'], 'original:assistant');
      expect(wire['focus_text'], 'same');
      expect(wire['segment_index'], 2);
    },
  );

  test(
    'retry preserves the exact quoted wire payload and request identity',
    () async {
      final quote = ReplyTarget(
        text: 'quoted',
        messageId: 'original:assistant',
        focusText: 'selected bubble',
        segmentIndex: 1,
        timestamp: DateTime(2026, 9, 13, 12),
      );
      backend.authRejected = true;
      controller.send('hello', replyToOverride: quote);
      await settle();
      backend.authRejected = false;
      final failed = controller.sent.singleWhere((m) => m.role == 'you');
      backend.offline = false;
      controller.retryMessage(failed);
      await settle();
      expect(backend.sentReplyTargets.map((r) => r?.toJson()), [
        quote.toJson(),
        quote.toJson(),
      ]);
      expect(backend.sentRequestIds, [failed.requestId, failed.requestId]);
    },
  );

  test(
    'HTTP replay cannot append a turn already restored from history',
    () async {
      backend.offline = false;
      backend.replyDisplayText = '<hl>echo:hello</hl>';
      backend.sendGate = Completer<void>();
      controller.send('hello');
      await Future<void>.delayed(Duration.zero);
      final user = controller.sent.singleWhere((m) => m.role == 'you');
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-13',
        'entries': [
          {
            'time': '12:00',
            'user': 'hello',
            'assistant': 'echo:hello',
            'turn_id': 'turn-1',
            'request_id': user.requestId,
          },
        ],
      });
      await controller.loadHistory(reconcileLocal: true);
      backend.sendGate!.complete();
      await settle();
      final all = [...controller.history, ...controller.sent];
      expect(
        all.where((m) => m.role == 'him' && m.text == 'echo:hello'),
        hasLength(1),
      );
      expect(
        all.singleWhere((m) => m.role == 'him').displayText,
        '<hl>echo:hello</hl>',
      );
      expect(all.singleWhere((m) => m.role == 'you').turnId, 'turn-1');
      expect(all.singleWhere((m) => m.role == 'you').requestId, user.requestId);
    },
  );

  test(
    'canonical media caches bytes and coalesces inflight downloads',
    () async {
      const digest =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      backend.mediaBytes = Uint8List.fromList([1, 2, 3]);
      backend.mediaGate = Completer<void>();
      const ref = ChatMediaRef(
        kind: 'image',
        filename: 'scene.png',
        sha256: digest,
      );
      final first = controller.loadCanonicalMedia(ref);
      final second = controller.loadCanonicalMedia(ref);
      backend.mediaGate!.complete();
      expect(await first, backend.mediaBytes);
      expect(await second, backend.mediaBytes);
      expect(backend.mediaDownloads, 1);
      expect(await controller.loadCanonicalMedia(ref), backend.mediaBytes);
      expect(backend.mediaDownloads, 1);
    },
  );

  test('canonical media skips unavailable and invalid fingerprints', () async {
    expect(
      await controller.loadCanonicalMedia(
        const ChatMediaRef(
          kind: 'image',
          filename: 'gone.png',
          sha256:
              'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          availability: 'unavailable',
        ),
      ),
      isNull,
    );
    expect(
      await controller.loadCanonicalMedia(
        const ChatMediaRef(kind: 'image', filename: 'gone.png', sha256: 'bad'),
      ),
      isNull,
    );
    expect(backend.mediaDownloads, 0);
  });

  test('canonical media treats download failure as a missing image', () async {
    expect(
      await controller.loadCanonicalMedia(
        const ChatMediaRef(
          kind: 'image',
          filename: 'gone.png',
          sha256:
              'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        ),
      ),
      isNull,
    );
    expect(backend.mediaDownloads, 1);
  });

  test(
    'history keeps tool receipts out of bubbles and gives each turn one reasoning anchor',
    () async {
      backend.offline = false;
      final receipt = {
        'source': 'reality',
        'event_id': 'event-1',
        'chain_id': 'chain-1',
        'char_id': 'char',
        'tool_name': 'read_document',
        'status': 'success',
      };
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-13',
        'entries': [
          {
            'time': '12:00',
            'user': 'question',
            'assistant': 'first',
            'turn_id': 't1',
          },
          {'time': '12:00', 'assistant': 'second', 'turn_id': 't1'},
          {
            'time': '12:01',
            'assistant': 'legacy action',
            'turn_id': 'old-action',
            'entry_kind': 'narration',
          },
          {'time': '12:02', 'tool_activity': receipt},
          {'time': '12:02', 'tool_activity': receipt},
        ],
      });
      await controller.loadHistory();
      expect(controller.history.map((m) => m.role), [
        'you',
        'reasoning',
        'him',
        'him',
        'narration',
        'tool',
      ]);
      expect(controller.history.last.toolActivity!.status, 'success');
      final anchor = controller.history[1].id;
      await controller.loadHistory(reconcileLocal: true);
      expect(controller.history[1].id, anchor);
      expect(controller.history.where((m) => m.role == 'tool'), hasLength(1));
    },
  );

  test(
    'notification opens reread history after native ack and preserve inline display',
    () async {
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-12',
        'entries': [
          {'time': '12:00', 'user': 'hi', 'assistant': 'old'},
        ],
      });
      await controller.start();
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-12',
        'entries': [
          {
            'time': '12:01',
            'user': 'hi',
            'assistant': 'new message',
            'turn_id': 't1',
            'assistant_display_text': '<hl>new</hl> message',
          },
        ],
      });
      await controller.catchUpFromNotification();
      expect(controller.history.last.text, 'new message');
      expect(controller.history.last.displayText, '<hl>new</hl> message');
      expect(
        controller.history.where((m) => m.role == 'reasoning').single.dateKey,
        '2026-09-12',
      );
      expect(backend.historyReads, 2);
    },
  );

  test(
    'offline pending replay keeps identity and skips history duplicates',
    () async {
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-12',
        'entries': [
          {
            'time': '12:01',
            'assistant': 'already in history',
            'turn_id': 'dup',
          },
        ],
      });
      await controller.start();
      settings.pending = [
        const PendingMobileEnvelope(
          content: 'already in history',
          id: 'dup',
          turnId: 'dup',
          origin: 'http://127.0.0.1:8080',
          owner: 'owner',
          charId: 'char-a',
          replayable: true,
        ),
        const PendingMobileEnvelope(
          content: 'offline only',
          id: 'fresh',
          turnId: 'fresh',
          origin: 'http://127.0.0.1:8080',
          owner: 'owner',
          charId: 'char-a',
          replayable: true,
        ),
        const PendingMobileEnvelope(content: 'legacy body', replayable: false),
      ];
      await controller.catchUpFromNotification();
      expect(
        controller.sent.where((m) => m.text == 'offline only'),
        hasLength(1),
      );
      expect(
        controller.sent.where((m) => m.text == 'already in history'),
        isEmpty,
      );
      expect(controller.sent.where((m) => m.text == 'legacy body'), isEmpty);
      expect(controller.sent.single.turnId, 'fresh');
      await controller.catchUpFromNotification();
      expect(
        controller.sent.where((m) => m.text == 'offline only'),
        hasLength(1),
      );
    },
  );

  test(
    'missing plugin still refreshes history and keeps a diagnostic error',
    () async {
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-12',
        'entries': [
          {'time': '12:00', 'assistant': 'from history', 'turn_id': 'h1'},
        ],
      });
      settings.pendingError = MissingPluginException(
        'consumePendingMobileEnvelopes',
      );
      await controller.catchUpFromNotification();
      expect(controller.history.last.text, 'from history');
      expect(controller.pendingHandoffError, isNotNull);
      expect(backend.historyReads, 1);
    },
  );
  test(
    'failed history does not complete initial sync so start can retry',
    () async {
      await controller.start();
      expect(controller.historyError, 'offline');
      expect(controller.historyLoaded, isFalse);
      expect(controller.mobileActive, isFalse);
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-12',
        'entries': [
          {'time': '12:00', 'assistant': 'recovered'},
        ],
      });
      await controller.start();
      expect(controller.historyLoaded, isTrue);
      expect(controller.historyError, isNull);
      expect(controller.history.last.text, 'recovered');
      expect(controller.mobileActive, isTrue);
    },
  );

  test('missing session character is unavailable, not unsupported', () async {
    final unbound = ChatController(
      backend: () => backend,
      token: () => 'test-token',
      settings: SettingsStore(settings),
      relay: RelayStatusService(settings),
      deliveryOrigin: () => 'http://127.0.0.1:8080',
      deliveryOwner: () => 'owner',
      deliveryCharId: () => null,
      resolvePresenceSession:
          ({required String charId, bool force = false}) async =>
              PresenceSessionGrant(
                sessionId: 'sess-$charId',
                charId: charId,
                ownerId: 'owner',
                domain: 'reality',
              ),
    );
    addTearDown(unbound.dispose);
    await unbound.start();
    expect(unbound.historyError, 'character_unavailable');
    expect(unbound.historyLoaded, isFalse);
  });

  test(
    'manual refresh recovers failed startup and coalesces repeated refreshes',
    () async {
      await controller.start();
      expect(controller.historyError, 'offline');
      expect(controller.mobileActive, isFalse);
      backend.offline = false;
      backend.gate = Completer<void>();
      final a = controller.refreshConnection();
      final b = controller.refreshConnection();
      expect(identical(a, b), isTrue);
      backend.gate!.complete();
      await a;
      expect(controller.historyLoaded, isTrue);
      expect(controller.historyError, isNull);
      expect(controller.mobileActive, isTrue);
      expect(controller.mobileError, isNull);
      expect(backend.activations, 2);
      expect(backend.wait, 0);
      final reads = backend.historyReads;
      await controller.refreshConnection();
      expect(
        backend.historyReads,
        reads + 1,
        reason:
            'A healthy refresh must fetch the latest history as a delivery fallback',
      );
    },
  );

  test(
    'refresh adds missed history, reconciles occurrences and retains a pending send',
    () async {
      backend.offline = false;
      final now = DateTime.now();
      final date =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      backend.day = ChatLogDay.fromJson({
        'date': date,
        'entries': [
          {'time': '10:00', 'user': 'hello', 'assistant': 'reply'},
          {'time': '10:01', 'user': 'other device', 'assistant': 'missed'},
        ],
      });
      final reply = ChatMessage(role: 'him', text: 'reply', time: '10:00');
      final pending = ChatMessage(
        role: 'you',
        text: 'still sending',
        time: '10:02',
      );
      controller.sent.addAll([
        ChatMessage(role: 'you', text: 'hello', time: '10:00'),
        reply,
        pending,
      ]);
      controller.sending = true;
      await controller.refreshConnection();
      expect(controller.history.map((m) => m.text), [
        'hello',
        'reply',
        'other device',
        'missed',
      ]);
      expect(controller.history[1].id, reply.id);
      expect(controller.sent.single.id, pending.id);
      await controller.refreshConnection();
      expect(controller.history.where((m) => m.text == 'reply'), hasLength(1));
      expect(controller.sent.single.id, pending.id);
    },
  );

  test(
    'image bytes and caption survive failure and multipart retry without duplicating bubble',
    () async {
      final file = PickedUploadFile(
        name: 'photo.png',
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      backend.authRejected = true;
      await controller.uploadFiles(
        [file],
        preview: '📎 photo.png',
        message: 'caption',
      );
      await settle();
      final failed = controller.sent.single;
      expect(failed.failed, isTrue);
      expect(failed.attachments.single.bytes, file.bytes);
      expect(
        failed.copyWith().attachments.single,
        same(failed.attachments.single),
      );
      expect(failed.settled().uploadNote, 'caption');
      backend.offline = false;
      backend.authRejected = false;
      controller.retryMessage(failed);
      await settle();
      expect(backend.uploads, 2);
      expect(backend.caption, 'caption');
      expect(backend.uploaded!.single.bytes, file.bytes);
      final userMessages = controller.sent.where((item) => item.role == 'you');
      expect(userMessages, hasLength(1));
      expect(userMessages.single.id, failed.id);
      expect(userMessages.single.failed, isFalse);
    },
  );

  test('character switch isolates a late send from the next scope', () async {
    backend.offline = false;
    backend.day = ChatLogDay.fromJson({
      'date': '2026-09-12',
      'entries': [
        {'time': '12:00', 'assistant': 'ready'},
      ],
    });
    await controller.start();
    backend.sendGate = Completer<void>();
    await controller.send('first');
    await settle();
    expect(controller.sending, isTrue);
    expect(controller.sent.where((m) => m.text == 'first'), hasLength(1));
    character = 'char-b';
    final reset = controller.resetForConnectionChange();
    await Future<void>.delayed(Duration.zero);
    controller.send('second');
    backend.sendGate!.complete();
    await reset;
    await settle();
    expect(controller.sent.where((m) => m.text == 'first'), isEmpty);
    expect(controller.sent.where((m) => m.text == 'second'), hasLength(1));
    expect(controller.sending, isFalse);
  });

  test('history session_not_found stops without rebinding', () async {
    backend.offline = false;
    backend.historySessionMisses = 1;
    backend.day = ChatLogDay.fromJson({
      'date': '2026-09-12',
      'entries': [
        {'time': '12:00', 'assistant': 'rebound'},
      ],
    });
    var forcedBinds = 0;
    PresenceSessionGrant grantFor(String charId, {bool force = false}) =>
        PresenceSessionGrant(
          sessionId: force ? 'sess-rebound' : 'sess-$charId',
          charId: charId,
          ownerId: 'owner',
          domain: 'reality',
        );
    final scoped = ChatController(
      backend: () => backend,
      token: () => 'test-token',
      settings: SettingsStore(settings),
      relay: RelayStatusService(settings),
      deliveryOrigin: () => 'http://127.0.0.1:8080',
      deliveryOwner: () => 'owner',
      deliveryCharId: () => 'char-a',
      resolvePresenceSession:
          ({required String charId, bool force = false}) async {
            if (force) forcedBinds += 1;
            return grantFor(charId, force: force);
          },
    );
    addTearDown(scoped.dispose);
    await scoped.start();
    expect(scoped.history, isEmpty);
    expect(scoped.historyError, isNotNull);
    expect(backend.historySessionIds, ['sess-char-a']);
    expect(forcedBinds, 0);
  });

  test(
    'session_not_found fails the message without rebinding or replay',
    () async {
      backend.offline = false;
      backend.sessionMisses = 1;
      var forcedBinds = 0;
      final scoped = ChatController(
        backend: () => backend,
        token: () => 'test-token',
        settings: SettingsStore(settings),
        relay: RelayStatusService(settings),
        deliveryOrigin: () => 'http://127.0.0.1:8080',
        deliveryOwner: () => 'owner',
        deliveryCharId: () => 'char-a',
        resolvePresenceSession:
            ({required String charId, bool force = false}) async {
              if (force) forcedBinds += 1;
              return PresenceSessionGrant(
                sessionId: force ? 'sess-rebound' : 'sess-$charId',
                charId: charId,
                ownerId: 'owner',
                domain: 'reality',
              );
            },
      );
      addTearDown(scoped.dispose);
      scoped.send('ping');
      for (var i = 0; i < 20 && (scoped.sending || backend.chats < 2); i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(backend.chats, 1);
      expect(backend.sentSessionIds, ['sess-char-a']);
      expect(backend.sentRequestIds, hasLength(1));
      expect(backend.sentRequestIds.first, startsWith('req_'));
      expect(forcedBinds, 0);
      expect(scoped.backendError, 'session_not_found');
      expect(scoped.sent.where((m) => m.role == 'him'), isEmpty);
      expect(scoped.sent.singleWhere((m) => m.role == 'you').failed, isTrue);
    },
  );

  test('manual retry reuses the failed bubble request_id', () async {
    backend.authRejected = true;
    controller.send('hello');
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    final failed = controller.sent.singleWhere((item) => item.role == 'you');
    expect(failed.failed, isTrue);
    expect(failed.requestId, startsWith('req_'));
    backend.offline = false;
    backend.authRejected = false;
    controller.retryMessage(failed);
    controller.retryMessage(failed);
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(backend.sentRequestIds, [failed.requestId, failed.requestId]);
    expect(
      controller.sent.singleWhere((item) => item.role == 'you').requestId,
      failed.requestId,
    );
  });

  test(
    'retry after a lost completed response does not execute a second turn',
    () async {
      backend.offline = false;
      backend.dropCompletedResponse = true;
      controller.send('hello');
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final failed = controller.sent.singleWhere((item) => item.role == 'you');
      expect(failed.uncertain, isTrue);
      expect(failed.failed, isFalse);
      expect(backend.chatExecutions, 1);
      controller.clock = () => DateTime.now().add(const Duration(minutes: 6));
      controller.retryMessage(failed);
      await settle();
      expect(backend.chatExecutions, 1);
      expect(backend.sentRequestIds, [failed.requestId]);
      expect(
        controller.sent.singleWhere((m) => m.role == 'you').uncertain,
        isTrue,
      );
    },
  );

  test('upload retry reuses request_id and does not re-ingest', () async {
    final file = PickedUploadFile(
      name: 'photo.png',
      bytes: Uint8List.fromList([1, 2, 3]),
    );
    backend.offline = false;
    backend.dropCompletedResponse = true;
    await controller.uploadFiles(
      [file],
      preview: '📎 photo.png',
      message: 'caption',
    );
    await settle();
    final failed = controller.sent.singleWhere((item) => item.role == 'you');
    expect(failed.uncertain, isTrue);
    expect(failed.requestId, startsWith('req_'));
    expect(backend.uploadExecutions, 1);
    controller.clock = () => DateTime.now().add(const Duration(minutes: 6));
    controller.retryMessage(
      controller.sent.singleWhere((item) => item.role == 'you'),
    );
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(backend.uploads, 1);
    expect(backend.uploadExecutions, 1);
    expect(backend.uploadedRequestIds, [failed.requestId]);
    expect(
      controller.sent.singleWhere((item) => item.role == 'you').id,
      failed.id,
    );
  });
  MobilePollMessage pollReply(String requestId) => MobilePollMessage.fromJson({
    'id': 'poll-1',
    'seq': 1,
    'content': 'late reply',
    'user_id': 'owner',
    'char_id': 'char-a',
    'request_id': requestId,
  });

  test(
    'timeout marks the send uncertain, not failed, and poll request_id clears it',
    () async {
      backend.networkDown = true; // BackendException without HTTP status
      controller.send('hello');
      await settle();
      final unsure = controller.sent.singleWhere((m) => m.role == 'you');
      expect(unsure.uncertain, isTrue);
      expect(unsure.failed, isFalse);
      expect(controller.backendError, isNull);
      backend.pollMessages = [pollReply('req_other')];
      await controller.pollMobile();
      expect(
        controller.sent.singleWhere((m) => m.role == 'you').uncertain,
        isTrue,
      );
      backend.pollMessages = [pollReply(unsure.requestId!)];
      await controller.pollMobile();
      final cleared = controller.sent.singleWhere((m) => m.role == 'you');
      expect(cleared.uncertain, isFalse);
      expect(cleared.failed, isFalse);
    },
  );

  test(
    'history refresh carrying the request_id clears an uncertain send',
    () async {
      backend.networkDown = true;
      controller.send('hello');
      await settle();
      final unsure = controller.sent.singleWhere((m) => m.role == 'you');
      expect(unsure.uncertain, isTrue);
      backend.networkDown = false;
      backend.offline = false;
      backend.day = ChatLogDay.fromJson({
        'date': '2026-09-13',
        'entries': [
          {
            'time': '12:00',
            'user': 'hello',
            'assistant': 'echo:hello',
            'turn_id': 't9',
            'request_id': unsure.requestId,
          },
        ],
      });
      await controller.loadHistory(reconcileLocal: true);
      final all = [...controller.history, ...controller.sent];
      expect(
        all.where((m) => m.role == 'you' && (m.uncertain || m.failed)),
        isEmpty,
      );
      expect(
        all.where((m) => m.role == 'you' && m.text == 'hello'),
        hasLength(1),
      );
    },
  );

  test(
    'a failure never falls back to marking the latest other message',
    () async {
      backend.offline = false;
      controller.send('first');
      await settle();
      backend.networkDown = true;
      controller.send('second');
      await settle();
      final users = controller.sent.where((m) => m.role == 'you').toList();
      expect(users.firstWhere((m) => m.text == 'first').uncertain, isFalse);
      expect(users.firstWhere((m) => m.text == 'first').failed, isFalse);
      expect(users.firstWhere((m) => m.text == 'second').uncertain, isTrue);
    },
  );

  test('an HTTP 500 leaves delivery unknown', () async {
    backend.offline = true; // harness answers HTTP 500
    controller.send('hello');
    await settle();
    final m = controller.sent.singleWhere((x) => x.role == 'you');
    expect(m.failed, isFalse);
    expect(m.uncertain, isTrue);
    expect(controller.backendError, isNull);
  });

  test('a response without turn_id is not a send failure', () async {
    backend.offline = false;
    backend.omitTurnId = true;
    controller.send('hello');
    await settle();
    final me = controller.sent.singleWhere((m) => m.role == 'you');
    expect(me.failed, isFalse);
    expect(me.uncertain, isFalse);
    expect(
      controller.sent.where((m) => m.role == 'reasoning' && m.failed),
      isEmpty,
    );
  });
}
