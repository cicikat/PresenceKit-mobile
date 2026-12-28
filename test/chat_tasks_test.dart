import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/controllers/voice_input_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/chat_task.dart';
import 'package:presencekit_mobile/models/screen_context.dart';
import 'package:presencekit_mobile/models/session_scope.dart';
import 'package:presencekit_mobile/models/tool_activity.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/services/platform_settings_channel.dart';
import 'package:presencekit_mobile/widgets/chat_scene.dart';

class _Direct extends HttpOverrides {
  HttpClient open() => super.createHttpClient(null);
}

class _Settings extends AppSettingsStore {
  String? outbox;
  @override
  Future<bool> isAllowedBaseUrl(String value) async =>
      Uri.parse(value).host == '127.0.0.1';
  @override
  Future<String?> loadChatOutbox() async => outbox;
  @override
  Future<void> saveChatOutbox(String value) async => outbox = value;
}

const fileId = '00112233445566778899aabbccddeeff';
const owner = 'fixture-owner',
    role = 'fixture_character',
    token = 'mobile-fixture';
const taskPath = '/v1/chat/tasks';
const userTurn = 'user-turn';
const replyTurn = 'aaaaaaaabbbbbbbbccccccccdddddddd';
const msgId = 'ffffffffeeeeeeeeddddddddcccccccc';

Map<String, dynamic> task(
  String status,
  int revision, {
  String request = 'req',
  bool reply = false,
}) => {
  'task_id': 'job-1',
  'request_id': request,
  'turn_id': userTurn,
  'revision': revision,
  'status': status,
  'summary': '整理资料',
  'created_at': 1700000000,
  'updated_at': 1700000010,
  if (reply)
    'reply': {
      'msg_id': msgId,
      'turn_id': replyTurn,
      'content': '整理好了。',
      'ts': 1700000010,
      'artifacts': [
        {
          'id': fileId,
          'filename': 'notes.md',
          'mime': 'text/markdown',
          'size': 9,
        },
      ],
    },
};

Future<void> waitFor(bool Function() ready) async {
  final end = DateTime.now().add(
    const Duration(seconds: bool.fromEnvironment('PK21_TASK_WORKER') ? 35 : 5),
  );
  while (!ready() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
  expect(ready(), isTrue);
}

class _Backend extends BackendClient {
  _Backend(String origin, _Settings store)
    : super(
        baseUrl: origin,
        settingsStore: store,
        httpClientFactory: _Direct().open,
      );
  @override
  Future<ChatLogDates> loadChatLogDates({
    required String token,
    String? sessionId,
    String? characterId,
  }) async => ChatLogDates.fromJson({'dates': []});
}

class _UiBackend extends _Backend {
  _UiBackend(super.origin, super.store);
  final moodWrites = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> bubbleMoods({
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
    required Map<String, dynamic> body,
  }) async {
    if (!body.containsKey('turns')) {
      moodWrites.add(body);
      return {'version': moodWrites.length};
    }
    return {
      'palette': ['👍', '❤️', '😂', '😮', '😢', '🙏', '👍🏽'],
      'rows': [
        for (int i = 0; i < 3; i++)
          {
            'side': 'assistant',
            'turn': replyTurn,
            'index': i,
            'text': 'part$i',
            'anchor': 'server$i',
            'version': moodWrites.length,
            'emoji': i == 1 && moodWrites.isNotEmpty
                ? moodWrites.last['emoji']
                : '',
          },
      ],
    };
  }

  int reads = 0;
  String state = 'running';
  bool offline = false;

  @override
  Future<List<ChatTask>> chatTasks({
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
  }) async {
    reads++;
    if (offline) throw const SocketException('offline');
    final row = task(state, reads, reply: state == 'failed');
    if (state == 'failed') {
      final reply = row['reply'] as Map;
      reply['content'] = '资料没有整理成功。';
      reply['artifacts'] = [];
      reply['delivered_at'] = 1700000020;
    }
    return [ChatTask.parse(row)!];
  }

  @override
  Future<MobileActivationResult> deactivateMobile({
    required String token,
  }) async => const MobileActivationResult(ok: true, active: false);
}

class _Binding {
  _Binding(this.backend, this.store);
  final _Backend backend;
  final _Settings store;
  String roleId = role;
  String session = 'test-session';
  int generation = 1;
  PresenceSessionGrant get grant => PresenceSessionGrant(
    sessionId: session,
    ownerId: owner,
    charId: roleId,
    domain: 'reality',
  );
  ChatController controller({Duration timeout = const Duration(seconds: 5)}) =>
      ChatController(
        backend: () => backend,
        token: () => token,
        settings: SettingsStore(store),
        relay: RelayStatusService(store),
        deliveryOrigin: () => backend.baseUrl,
        deliveryOwner: () => owner,
        deliveryCharId: () => roleId,
        networkChanges: const Stream<void>.empty(),
        resolvePresenceSession:
            ({required String charId, bool force = false}) async => grant,
        voiceScope: () => VoiceInputScope(
          origin: backend.baseUrl,
          grant: grant,
          generation: generation,
        ),
        outgoingAttemptTimeout: timeout,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const fixture = String.fromEnvironment('PK21_TASK_FIXTURE');
  const session = String.fromEnvironment('PK21_TASK_SESSION');
  final inbox = <Map<String, dynamic>>[];
  bool dropFile = false;
  Completer<void>? hold;
  setUp(() {
    inbox.clear();
    dropFile = false;
    hold = null;
    PlatformSettingsChannel.debugForceChannelAvailable = true;
    messenger.setMockMethodCallHandler(PlatformSettingsChannel.channel, (
      call,
    ) async {
      switch (call.method) {
        case 'stashPendingMobileEnvelopes':
          final args = call.arguments as Map;
          final row = (args['items'] as List).single as Map;
          await hold?.future;
          inbox.removeWhere((m) => m['id'] == row['id']);
          inbox.add({
            ...Map<String, dynamic>.from(row),
            'replayable': true,
            'origin': args['origin'],
            'owner': args['owner'],
            if (dropFile) 'artifacts': [],
          });
        case 'peekPendingMobileEnvelopes':
          return inbox;
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(PlatformSettingsChannel.channel, null);
    PlatformSettingsChannel.debugForceChannelAvailable = false;
  });

  if (fixture.isNotEmpty) {
    test(
      'real scoped FastAPI: read, durable inbox, acknowledge and reload',
      () async {
        expect(RegExp(r'^http://127\.0\.0\.1:\d+$').hasMatch(fixture), isTrue);
        final store = _Settings();
        final binding = _Binding(_Backend(fixture, store), store)
          ..session = session;
        final controller = binding.controller(
          timeout: const Duration(seconds: 40),
        );
        addTearDown(controller.dispose);
        if (const bool.fromEnvironment('PK21_TASK_WORKER')) {
          await controller.send('生成文件');
          await waitFor(
            () => controller.timeline.any(
              (m) => m.task?.state == ChatTaskState.running,
            ),
          );
          await waitFor(() => !controller.sending);
          final card = controller.timeline.singleWhere((m) => m.task != null);
          await controller.send('聊别的');
          await waitFor(
            () =>
                !controller.sending &&
                controller.lastBackendReply?.reply == '好。',
          );
          controller.pausePolling();
          final client = _Direct().open();
          try {
            final release = await client.postUrl(
              Uri.parse('$fixture/fixture/release'),
            );
            release.followRedirects = false;
            final response = await release.close();
            expect(response.statusCode, 200);
            await response.drain<void>();
          } finally {
            client.close(force: true);
          }
          controller.resumePolling();
          await waitFor(
            () => controller.timeline.any((m) => m.text == '已写入 42。'),
          );
          await controller.refreshTasks();
          expect(
            controller.timeline.singleWhere((m) => m.task != null).id,
            card.id,
          );
          expect(
            controller.timeline.where((m) => m.text == '已写入 42。'),
            hasLength(1),
          );
          expect(
            controller.timeline
                .where((m) => m.artifacts.isNotEmpty)
                .single
                .artifacts
                .single
                .filename,
            'result.txt',
          );
          final replay = binding.controller();
          addTearDown(replay.dispose);
          await replay.refreshTasks();
          expect(
            replay.timeline
                .singleWhere((m) => m.task != null)
                .task
                ?.reply
                ?.delivered,
            isTrue,
          );
          return;
        }
        await controller.refreshTasks();
        expect(controller.timeline.single.task?.state, ChatTaskState.running);
        await controller.refreshTasks();
        expect(inbox.single['turn_id'], replyTurn);
        expect(
          controller.timeline
              .where((m) => m.artifacts.isNotEmpty)
              .single
              .artifacts
              .single
              .filename,
          'notes.md',
        );
        final cold = binding.controller();
        addTearDown(cold.dispose);
        await cold.refreshTasks();
        expect(cold.timeline.where((m) => m.text == '整理好了。'), hasLength(1));
        expect(
          cold.timeline
              .where((m) => m.task != null)
              .single
              .task
              ?.reply
              ?.delivered,
          isTrue,
        );
      },
      timeout: const Timeout(Duration(seconds: 100)),
    );
    return;
  }

  test(
    'malformed reply never admits a partial attachment or unauthorized payload',
    () {
      final done = task('succeeded', 4, reply: true);
      final raw = done['reply'] as Map;
      raw['artifacts'] = [
        {'id': 'broken', 'filename': 'drop.md'},
      ];
      expect(ChatTask.parse(done)?.reply, isNull);
      raw['artifacts'] = [];
      raw['turn_id'] = userTurn;
      expect(ChatTask.parse(done)?.reply, isNull);
      expect(ChatTask.parse({...done, 'revision': 0}), isNull);
      expect(
        ChatTask.parse({...done, 'status': 'deadline'})?.state,
        ChatTaskState.unknown,
      );
      expect(ChatTask.parse(task('running', 3, reply: true))?.reply, isNull);
    },
  );

  group('controller over loopback HTTP', () {
    late HttpServer server;
    late _Binding binding;
    late ChatController controller;
    late List<Map<String, dynamic>> rows;
    late List<String> dispatches;
    late List<String?> taskHeaders;
    late List<String> uploadBodies;
    late List<Map> receipts;
    late List<String> auth;
    late int reads;
    late bool networkDown, dropAck, delayChat;
    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final origin = 'http://127.0.0.1:${server.port}';
      final store = _Settings();
      binding = _Binding(_Backend(origin, store), store);
      controller = binding.controller(
        timeout: const Duration(milliseconds: 500),
      );
      rows = [];
      dispatches = [];
      taskHeaders = [];
      uploadBodies = [];
      receipts = [];
      auth = [];
      reads = 0;
      networkDown = false;
      dropAck = false;
      delayChat = false;
      server.listen((r) async {
        final path = r.uri.path;
        final raw = path == '/upload/ingest'
            ? await latin1.decoder.bind(r).join()
            : await utf8.decoder.bind(r).join();
        if (path == '/upload/ingest') uploadBodies.add(raw);
        r.response.headers.contentType = ContentType.json;
        Object result = {};
        if (path.startsWith(taskPath)) {
          auth.add(
            '${r.headers.value("authorization")}:${r.headers.value("X-Presence-Session")}',
          );
        }
        if (path == '/mobile/chat' || path == '/upload/ingest') {
          taskHeaders.add(r.headers.value('X-Presence-Tasks'));
          final id = path == '/mobile/chat'
              ? jsonDecode(raw)['request_id'] as String
              : 'upload';
          dispatches.add(id);
          if (delayChat) {
            await Future<void>.delayed(const Duration(milliseconds: 850));
          }
          result = {
            'reply': '收到',
            'turn_id': 'answer-${dispatches.length}',
            'critical_written': true,
          };
        } else if (path == taskPath) {
          reads++;
          if (networkDown) r.response.statusCode = 503;
          result = {'tasks': rows};
        } else if (path == '$taskPath/ack') {
          receipts.add(jsonDecode(raw) as Map);
          if (dropAck) r.response.statusCode = 503;
          result = {'ok': !dropAck};
        }
        r.response.write(jsonEncode(result));
        await r.response.close();
      });
    });
    tearDown(() async {
      controller.dispose();
      await server.close(force: true);
    });

    test(
      'dispatch releases chat; reconnect merges card and distinct reply once',
      () async {
        expect(await controller.send('做份资料'), isTrue);
        await waitFor(() => dispatches.length == 1 && !controller.sending);
        final running = task('running', 2, request: dispatches.first);
        rows = [running, running];
        await waitFor(() => controller.timeline.any((m) => m.task != null));
        final marker = controller.timeline
            .singleWhere((m) => m.task != null)
            .id;
        expect(await controller.send('聊点别的'), isTrue);
        await waitFor(() => dispatches.length == 2 && !controller.sending);
        expect(dispatches.toSet(), hasLength(2));
        expect(taskHeaders, ['1', '1']);
        controller.pausePolling();
        networkDown = true;
        controller.resumePolling();
        await waitFor(() => controller.timeline.any((m) => m.taskUnavailable));
        expect(controller.timeline.any((m) => m.failed), isFalse);
        networkDown = false;
        rows = [
          task('succeeded', 3, request: dispatches.first, reply: true),
          running,
        ];
        await controller.refreshTasks();
        await waitFor(() => receipts.isNotEmpty);
        expect(reads, greaterThanOrEqualTo(3));
        expect(receipts.single, {'task_id': 'job-1', 'msg_id': msgId});
        expect(auth.every((h) => h == 'Bearer $token:test-session'), isTrue);
        controller.history.addAll([
          ChatMessage(
            role: 'tool',
            time: '',
            text: 'duplicate',
            toolActivity: ToolActivity.tryParse({
              'source': 'reality',
              'char_id': role,
              'tool_name': 'sandbox',
              'event_id': 'e',
              'task_id': 'job-1',
            }),
          ),
          ChatMessage(role: 'him', time: '', text: '整理好了。', turnId: msgId),
          ChatMessage(role: 'him', time: '', text: '整理好了。', turnId: replyTurn),
        ]);
        await controller.refreshTasks();
        final feed = controller.timeline;
        expect(feed.singleWhere((m) => m.task != null).id, marker);
        expect(feed.any((m) => m.text == 'duplicate'), isFalse);
        expect(feed.where((m) => m.text == '整理好了。'), hasLength(1));
        expect(
          feed.where((m) => m.artifacts.isNotEmpty).single.artifacts.single.id,
          fileId,
        );
        expect(receipts, hasLength(1));
        expect(dispatches, hasLength(2));
      },
    );

    test(
      'activity is not a task verdict; stale snapshots never undo completion',
      () async {
        for (final event in ['activity1', 'activity2']) {
          controller.history.add(
            ChatMessage(
              role: 'tool',
              time: '',
              text: 'tool',
              toolActivity: ToolActivity.tryParse({
                'source': 'reality',
                'event_id': event,
                'task_id': 'job-1',
                'char_id': role,
                'tool_name': 'sandbox',
                'status': 'error',
              }),
            ),
          );
        }
        networkDown = true;
        await controller.refreshTasks();
        expect(controller.timeline.single.task?.state, ChatTaskState.unknown);
        networkDown = false;
        rows = [task('succeeded', 4, reply: true)];
        await controller.refreshTasks();
        rows = [task('running', 3)];
        await controller.refreshTasks();
        expect(
          controller.timeline.where((m) => m.task != null).single.task?.state,
          ChatTaskState.succeeded,
        );
        expect(
          controller.timeline.where((m) => m.artifacts.isNotEmpty),
          hasLength(1),
        );
        binding.generation++;
        expect(controller.timeline, isEmpty);
      },
    );

    test('confirmed task does not wait for suspended chat HTTP', () async {
      delayChat = true;
      await controller.send('长任务');
      await waitFor(() => dispatches.isNotEmpty);
      rows = [task('queued', 1, request: dispatches.single)];
      await controller.refreshTasks();
      delayChat = false;
      await controller.send('问一下时间');
      await waitFor(() => dispatches.length == 2 && !controller.sending);
      expect(
        controller.timeline.where((row) => row.task != null),
        hasLength(1),
      );
      expect(
        controller.timeline.any((row) => row.uncertain || row.failed),
        isFalse,
      );
      expect(dispatches.toSet(), hasLength(2));
    });

    test(
      'outcome unknown only reconciles original request, never dispatches again',
      () async {
        delayChat = true;
        await controller.send('慢任务');
        await waitFor(() => controller.timeline.any((m) => m.uncertain));
        final sent = controller.timeline.firstWhere((m) => m.uncertain);
        expect(controller.canRetryMessage(sent), isFalse);
        rows = [task('running', 2, request: dispatches.single)];
        controller.retryMessage(sent);
        await waitFor(() => controller.timeline.any((m) => m.task != null));
        await waitFor(() => controller.pendingOutgoing.isEmpty);
        expect(
          controller.timeline.any((m) => m.failed || m.uncertain),
          isFalse,
        );
        expect(dispatches, hasLength(1));
      },
    );

    test(
      'broken inbox, failed ACK and repeated GET never replay the job',
      () async {
        rows = [task('succeeded', 2, reply: true)];
        dropFile = true;
        await controller.refreshTasks();
        expect(receipts, isEmpty);
        dropFile = false;
        dropAck = true;
        await controller.refreshTasks();
        expect(receipts, hasLength(1));
        dropAck = false;
        await controller.refreshTasks();
        await controller.refreshTasks();
        expect(receipts, hasLength(2));
        expect(receipts.first, receipts.last);
        expect(dispatches, isEmpty);
        expect(controller.timeline, hasLength(3));
      },
    );

    test(
      'role switch while committing the inbox forbids ACK and display',
      () async {
        rows = [task('succeeded', 2, reply: true)];
        hold = Completer<void>();
        final pending = controller.refreshTasks();
        await waitFor(() => controller.timeline.any((m) => m.task != null));
        binding.roleId = 'different';
        hold!.complete();
        await pending;
        expect(controller.timeline, isEmpty);
        expect(receipts, isEmpty);
      },
    );

    test(
      'three uncaptioned screenshots travel in one ordered upload',
      () async {
        final files = [
          for (var i = 0; i < 3; i++)
            PickedUploadFile(
              name: 'screen-$i.png',
              bytes: Uint8List(512 * 1024)..fillRange(0, 512 * 1024, 180 + i),
            ),
        ];
        final response = await binding.backend.uploadFiles(
          files: files,
          token: token,
          requestId: 'request-for-three-images',
          sessionId: binding.session,
        );
        expect(response.criticalWritten, isTrue);
        final body = uploadBodies.single;
        expect(body, contains('request-for-three-images'));
        final parts = body.split('name="files"; filename="');
        expect(parts, hasLength(4));
        for (var i = 0; i < files.length; i++) {
          final part = parts[i + 1];
          expect(part, startsWith(files[i].name));
          final offset = part.indexOf('\r\n\r\n') + 4;
          final end = offset + files[i].bytes.length;
          expect(part.substring(offset, end), latin1.decode(files[i].bytes));
          expect(part.substring(end), startsWith('\r\n--'));
        }
      },
    );

    test(
      'mobile multipart advertises tasks only with scoped mobile grant',
      () async {
        await binding.backend.uploadFiles(
          files: [
            PickedUploadFile(name: 'x.txt', bytes: Uint8List.fromList([65])),
          ],
          token: token,
          requestId: 'upload-1',
          sessionId: binding.session,
        );
        expect(taskHeaders, ['1']);
      },
    );
  });

  testWidgets(
    'single task card: offline is read-only, only confirmed failure is red',
    (tester) async {
      final store = _Settings();
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final backend = _UiBackend('http://127.0.0.1:12345', store);
      final controller = _Binding(backend, store).controller();
      addTearDown(controller.dispose);
      await controller.refreshTasks();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatScene(
              c: YxPalette.light,
              layout: DailyLayout.classic,
              dark: false,
              prefs: YxPrefs(showToolActivity: false),
              profileDisplayName: '林屿',
              profileAvatarBytes: null,
              userName: '我',
              controller: controller,
              onOpenDrawer: () {},
              onOpenSettings: () {},
              onOpenAttach: () {},
              onToggleTheme: () {},
              onLockNow: () {},
              onOpenOrderAccessibility: () {},
              onOpenMeituan: () {},
              onOpenTaobao: () {},
              onShowOrderBubble: () {},
              onVoiceRecordStart: () async => null,
              onVoiceRecordStop: () async => const VoiceInputResult(),
              onVoiceRecordCancel: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('进行中'), findsOneWidget);
      backend.offline = true;
      await tester.tap(find.byTooltip('查询进度'));
      await tester.pump();
      expect(find.text('暂时查不到进度'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      backend.offline = false;
      backend.state = 'failed';
      await tester.tap(find.byTooltip('查询进度'));
      await tester.pump();
      expect(find.text('任务失败'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.byTooltip('查询进度'), findsNothing);
      expect(find.text('整理资料'), findsOneWidget);
      expect(backend.reads, 3);
      controller.pausePolling();
      await tester.pump(const Duration(seconds: 8));
      expect(backend.reads, 3);
    },
  );
  testWidgets(
    'double tap opens only the selected bubble and writes after choosing',
    (tester) async {
      final store = _Settings();
      final backend = _UiBackend('http://127.0.0.1:12345', store);
      final controller = _Binding(backend, store).controller();
      addTearDown(controller.dispose);
      for (int i = 0; i < 3; i++) {
        controller.history.add(
          ChatMessage(role: 'him', time: '', text: 'part$i', turnId: replyTurn),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatScene(
              c: YxPalette.light,
              layout: DailyLayout.classic,
              dark: false,
              prefs: YxPrefs(showToolActivity: false),
              profileDisplayName: '林屿',
              profileAvatarBytes: null,
              userName: '我',
              controller: controller,
              onOpenDrawer: () {},
              onOpenSettings: () {},
              onOpenAttach: () {},
              onToggleTheme: () {},
              onLockNow: () {},
              onOpenOrderAccessibility: () {},
              onOpenMeituan: () {},
              onOpenTaobao: () {},
              onShowOrderBubble: () {},
              onVoiceRecordStart: () async => null,
              onVoiceRecordStop: () async => const VoiceInputResult(),
              onVoiceRecordCancel: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      Future<void> tap(int i) async {
        await tester.tap(find.text('part$i', findRichText: true));
        await tester.pump(const Duration(milliseconds: 90));
      }

      await tester.longPress(find.text('part1', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('复制'), findsOneWidget);
      expect(find.text('😢'), findsNothing);
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      await tap(0);
      await tap(1);
      await tester.pumpAndSettle();
      expect(find.text('😢'), findsNothing);
      await tester.pump(const Duration(milliseconds: 400));
      await tap(1);
      await tap(1);
      await tester.pumpAndSettle();
      expect(find.text('😢'), findsOneWidget);
      expect(backend.moodWrites, isEmpty);
      await tester.tap(find.text('😢'));
      await tester.pumpAndSettle();
      expect(backend.moodWrites.single['anchor'], 'server1');
      expect(backend.moodWrites.single['emoji'], '😢');
      await tap(1);
      await tap(1);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(IconButton), matching: find.text('😢')),
      );
      await tester.pumpAndSettle();
      expect(backend.moodWrites.last['emoji'], '');
      controller.pausePolling();
    },
  );
}
