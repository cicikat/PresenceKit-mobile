import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/chat_delivery_receipt.dart';
import 'package:presencekit_mobile/models/session_scope.dart';
import 'package:presencekit_mobile/models/screen_context.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/services/platform_settings_channel.dart';

const token = 'mobile-fixture';
const text = '等你周五面试结束，我再问问你怎么样';
const turn = 'canonical-10e-turn';
const route = '/v1/chat/delivery-receipts';

Map<String, dynamic> finalChat(String requestId, String sessionId) => {
  'reply': text,
  'msg_id': turn,
  'turn_id': turn,
  'request_id': requestId,
  'session_id': sessionId,
  'char_id': 'char-a',
  'domain': 'reality',
  'critical_written': true,
  'state': 'completed',
  'delivery_receipt': {
    'v': 1,
    'channel': 'mobile',
    'turn_id': turn,
    'request_id': requestId,
    'char_id': 'char-a',
    'expires_at': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600,
    'proof': 'a' * 64,
  },
};

class _RealHttp extends HttpOverrides {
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

class _Backend extends BackendClient {
  _Backend(String url, AppSettingsStore settings)
    : super(
        baseUrl: url,
        settingsStore: settings,
        httpClientFactory: _RealHttp().open,
      );

  int acknowledged = 0;

  @override
  Future<void> acknowledgeChatDelivery(
    MobileDeliveryReceipt receipt, {
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
  }) async {
    await super.acknowledgeChatDelivery(
      receipt,
      token: token,
      sessionId: sessionId,
      stillCurrent: stillCurrent,
    );
    acknowledged++;
  }

  @override
  Future<ChatLogDates> loadChatLogDates({
    required String token,
    String? sessionId,
    String? characterId,
  }) async => ChatLogDates.fromJson({'dates': []});
}

Future<void> waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue, reason: 'chat flow did not finish');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late HttpServer server;
  late String origin;
  late _Settings settings;
  late ChatController controller;
  late PresenceSessionGrant liveGrant;
  late int scopeGeneration;
  late List<Map<String, dynamic>> inbox;
  late List<Map<String, dynamic>> acks;
  late List<String> sends;
  late List<String> events;
  late Completer<void>? stashGate;
  late bool failStash;
  late bool wrongInbox;
  late bool dropInboxArtifacts;
  late bool rejectAck;
  late Map<String, dynamic> Function(Map<String, dynamic>) transform;

  ChatController makeController(_Backend backend) {
    return ChatController(
      backend: () => backend,
      token: () => token,
      settings: SettingsStore(settings),
      relay: RelayStatusService(settings),
      deliveryOrigin: () => origin,
      deliveryOwner: () => liveGrant.ownerId,
      deliveryCharId: () => liveGrant.charId,
      resolvePresenceSession:
          ({required String charId, bool force = false}) async => liveGrant,
      voiceScope: () => VoiceInputScope(
        origin: origin,
        generation: scopeGeneration,
        grant: liveGrant,
      ),
    );
  }

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    origin = 'http://127.0.0.1:${server.port}';
    settings = _Settings();
    liveGrant = const PresenceSessionGrant(
      sessionId: 'scope-a',
      charId: 'char-a',
      ownerId: 'owner',
      domain: 'reality',
    );
    scopeGeneration = 1;
    inbox = [];
    acks = [];
    sends = [];
    events = [];
    stashGate = null;
    failStash = false;
    wrongInbox = false;
    dropInboxArtifacts = false;
    rejectAck = false;
    transform = (value) => value;
    PlatformSettingsChannel.debugForceChannelAvailable = true;
    server.listen((request) async {
      final path = request.uri.path;
      final sessionId = request.headers.value('X-Presence-Session');
      final authorization = request.headers.value(
        HttpHeaders.authorizationHeader,
      );
      final raw = await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType.json;
      if (path == route) {
        events.add('server_ack');
        acks.add({
          'authorization': authorization,
          'session': sessionId,
          'body': jsonDecode(raw),
        });
        request.response.statusCode = rejectAck ? 404 : 200;
        request.response.write(jsonEncode({'ok': !rejectAck}));
      } else if (path == '/mobile/chat' || path == '/upload/ingest') {
        sends.add(path);
        final id = path == '/mobile/chat'
            ? (jsonDecode(raw) as Map)['request_id'] as String
            : RegExp(
                r'name="request_id"\r\n\r\n([^\r\n]+)',
              ).firstMatch(raw)!.group(1)!;
        request.response.write(
          jsonEncode(transform(finalChat(id, sessionId!))),
        );
      } else {
        request.response.write('{}');
      }
      await request.response.close();
    });
    messenger.setMockMethodCallHandler(PlatformSettingsChannel.channel, (
      call,
    ) async {
      switch (call.method) {
        case 'stashPendingMobileEnvelopes':
          final params = call.arguments as Map;
          expect(params['origin'], origin);
          expect(params['owner'], liveGrant.ownerId);
          final item = Map<String, dynamic>.from(
            (params['items'] as List).single as Map,
          );
          expect(item.containsKey('proof'), isFalse);
          expect(item.containsKey('delivery_receipt'), isFalse);
          events.add('native_stash');
          await stashGate?.future;
          if (failStash) throw PlatformException(code: 'prefs_write_failed');
          inbox.add({
            ...item,
            'origin': origin,
            'owner': liveGrant.ownerId,
            'replayable': true,
            if (dropInboxArtifacts) 'artifacts': [],
            if (wrongInbox) 'char_id': 'old-character',
          });
          events.add('native_commit');
        case 'peekPendingMobileEnvelopes':
          final params = call.arguments as Map;
          expect(params['origin'], origin);
          expect(params['owner'], liveGrant.ownerId);
          expect(params['charId'], liveGrant.charId);
          events.add('native_peek');
          return inbox;
      }
      return null;
    });
    controller = makeController(_Backend(origin, settings));
  });

  const fixture = String.fromEnvironment('PK_RECEIPT_FIXTURE');
  if (fixture.isNotEmpty) {
    test(
      'live backend: received promise appears in a second device grant',
      () async {
        expect(RegExp(r'^http://127\.0\.0\.1:\d+$').hasMatch(fixture), isTrue);
        controller.dispose();
        origin = fixture;
        final backend = _Backend(origin, settings);
        liveGrant = await backend.createPresenceSession(
          token: token,
          charId: 'fixture_character',
        );
        expect(liveGrant.ownerId, 'fixture-owner');
        controller = makeController(backend);
        await controller.send('聊一聊');
        await waitFor(() => backend.acknowledged == 1);
        expect(events, ['native_stash', 'native_commit', 'native_peek']);
        expect(inbox.single['content'], text);
        const peerToken = 'mobile-peer';
        final second = await backend.createPresenceSession(
          token: peerToken,
          charId: liveGrant.charId,
        );
        expect(second.sessionId, isNot(liveGrant.sessionId));
        final lookup = await backend.sendChat(
          '你上次答应了我什么？',
          token: peerToken,
          sessionId: second.sessionId,
        );
        expect(lookup.reply, contains(text));
        expect(lookup.reply, contains('等待条件'));
      },
    );
  }

  tearDown(() async {
    controller.dispose();
    await server.close(force: true);
    messenger.setMockMethodCallHandler(PlatformSettingsChannel.channel, null);
    PlatformSettingsChannel.debugForceChannelAvailable = false;
  });

  test(
    'ordinary final reaches the durable inbox before the scoped HTTP receipt',
    () async {
      stashGate = Completer<void>();
      await controller.send('聊聊面试');
      await waitFor(() => events.contains('native_stash'));
      expect(acks, isEmpty);
      stashGate!.complete();
      await waitFor(() => acks.length == 1);
      expect(sends, ['/mobile/chat']);
      expect(events, [
        'native_stash',
        'native_commit',
        'native_peek',
        'server_ack',
      ]);
      expect(acks.single['authorization'], 'Bearer $token');
      expect(acks.single['session'], 'scope-a');
      final body = acks.single['body'] as Map;
      expect(
        body.keys,
        unorderedEquals([
          'v',
          'channel',
          'char_id',
          'turn_id',
          'request_id',
          'expires_at',
          'proof',
        ]),
      );
      expect(body['turn_id'], turn);
      expect(body['request_id'], inbox.single['request_id']);
      expect(
        controller.sent.where((row) => row.role == 'him').single.text,
        text,
      );
      expect(controller.lastBackendReply!.deliveryReceipt, isNull);
    },
  );

  test('upload uses the same scoped receipt path', () async {
    await controller.uploadFiles(
      [
        PickedUploadFile(name: 'fixture.txt', bytes: Uint8List.fromList([65])),
      ],
      preview: 'fixture.txt',
      message: '请看看',
    );
    await waitFor(() => acks.length == 1);
    expect(sends, ['/upload/ingest']);
    expect(events, [
      'native_stash',
      'native_commit',
      'native_peek',
      'server_ack',
    ]);
  });

  for (final switchRole in [false, true]) {
    test(
      'change role: $switchRole, invalidate original grant during commit',
      () async {
        stashGate = Completer<void>();
        await controller.send('切换会话');
        await waitFor(() => events.contains('native_stash'));
        liveGrant = PresenceSessionGrant(
          sessionId: 'new-scope',
          charId: switchRole ? 'char-b' : 'char-a',
          ownerId: 'owner',
          domain: 'reality',
        );
        scopeGeneration++;
        stashGate!.complete();
        await waitFor(() => events.contains('native_commit'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(events, ['native_stash', 'native_commit']);
        expect(acks, isEmpty);
        expect(sends, ['/mobile/chat']);
      },
    );
  }

  test('withdrawing the turn during commit suppresses the receipt', () async {
    stashGate = Completer<void>();
    await controller.send('删除这轮');
    await waitFor(() => events.contains('native_stash'));
    controller.runtime.conversationControl.hidden.add(turn);
    stashGate!.complete();
    await waitFor(() => events.contains('native_commit'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(events, ['native_stash', 'native_commit']);
    expect(acks, isEmpty);
  });

  test('durable failure never acknowledges or blocks final chat', () async {
    failStash = true;
    await controller.send('持久化失败');
    await waitFor(() => events.contains('native_stash'));
    expect(events, ['native_stash']);
    expect(acks, isEmpty);
    expect(controller.sent.where((row) => row.role == 'him').single.text, text);
  });

  test(
    'an existing inbox row from the wrong scope cannot be a receipt',
    () async {
      wrongInbox = true;
      await controller.send('同 ID、不同角色');
      await waitFor(() => events.contains('native_peek'));
      expect(acks, isEmpty);
    },
  );

  test(
    'missing artifact in the durable inbox cannot acknowledge a share',
    () async {
      dropInboxArtifacts = true;
      transform = (value) => value
        ..['artifacts'] = [
          {
            'id': 'b' * 32,
            'filename': 'fixture.txt',
            'mime': 'text/plain',
            'size': 1,
          },
        ];
      await controller.send('检查产物回执');
      await waitFor(() => events.contains('native_peek'));
      expect(acks, isEmpty);
    },
  );

  test(
    'endpoint rejection does not replay an already accepted final reply',
    () async {
      rejectAck = true;
      await controller.send('服务不识别回执');
      await waitFor(() => acks.length == 1);
      expect(sends, ['/mobile/chat']);
      expect(controller.runtime.outboxRows, isEmpty);
      expect(
        controller.sent.where((row) => row.role == 'him').single.text,
        text,
      );
    },
  );

  test(
    'older backend without proof delivers chat without receipt activity',
    () async {
      transform = (value) => value..remove('delivery_receipt');
      await controller.send('旧服务');
      await waitFor(() => controller.lastBackendReply != null);
      expect(events, isEmpty);
      expect(acks, isEmpty);
      expect(
        controller.sent.where((row) => row.role == 'him').single.text,
        text,
      );
    },
  );

  test(
    'optional receipt rejects partial/malformed/conflicting final metadata',
    () {
      final variations = <void Function(Map<String, dynamic>)>[
        (m) => m['state'] = 'stopped',
        (m) => m['state'] = 'interrupted',
        (m) => m['status'] = 'failed',
        (m) => m['critical_written'] = false,
        (m) => m.remove('critical_written'),
        (m) => m['reply'] = ' ',
        (m) => m['reply'] = 123,
        (m) => m['request_id'] = 'wrong',
        (m) => m['turn_id'] = 'wrong',
        (m) => m['char_id'] = 'wrong',
        (m) => m.remove('session_id'),
        (m) => m['domain'] = 'dream',
        (m) => (m['delivery_receipt'] as Map)['v'] = 1.0,
        (m) => (m['delivery_receipt'] as Map)['channel'] = 'desktop',
        (m) => (m['delivery_receipt'] as Map)['proof'] = 'invalid',
        (m) => (m['delivery_receipt'] as Map)['extra'] = 'unexpected',
      ];
      for (final invalidate in variations) {
        final value = finalChat('req-m', 'scope-a');
        invalidate(value);
        expect(BackendChatResponse.fromJson(value).deliveryReceipt, isNull);
      }
      final validMap = finalChat('req-m', 'scope-a');
      final valid = BackendChatResponse.fromJson(validMap).deliveryReceipt!;
      expect(valid.matches(liveGrant, 'req-m', turn), isTrue);
      expect(valid.matches(liveGrant, 'different', turn), isFalse);
      expect(valid.matches(liveGrant, 'req-m', 'different'), isFalse);
      (validMap['delivery_receipt'] as Map)['expires_at'] = 1;
      expect(
        BackendChatResponse.fromJson(
          validMap,
        ).deliveryReceipt!.matches(liveGrant, 'req-m', turn),
        isFalse,
      );
    },
  );
}
