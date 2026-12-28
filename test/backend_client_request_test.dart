// Request-layer tests for BackendClient. BackendClient talks to dart:io's
// HttpClient directly (no package:http), so these fakes implement just
// enough of the abstract dart:io HTTP interfaces (via `noSuchMethod`
// forwarding for the unused surface) to drive `_request` end to end without
// a real socket.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/models/session_scope.dart';

VoiceInputScope voiceScope(
  String session, {
  String character = 'char-a',
  int generation = 1,
}) => VoiceInputScope(
  origin: 'http://127.0.0.1:8080',
  generation: generation,
  grant: PresenceSessionGrant(
    sessionId: session,
    charId: character,
    ownerId: 'fixture-owner',
    domain: 'reality',
  ),
);

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, String> values = {};
  ContentType? _contentType;

  @override
  ContentType? get contentType => _contentType;

  @override
  set contentType(ContentType? value) => _contentType = value;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value.toString();
  }

  @override
  List<String>? operator [](String name) {
    final target = name.toLowerCase();
    for (final entry in values.entries) {
      if (entry.key.toLowerCase() == target) return [entry.value];
    }
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this._client);

  final _FakeHttpClient _client;
  final BytesBuilder _body = BytesBuilder();

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  void write(Object? object) => _body.add(utf8.encode(object.toString()));

  @override
  void add(List<int> data) => _body.add(data);

  @override
  Future<HttpClientResponse> close() async {
    _client.lastRequestHeaders = (headers as _FakeHttpHeaders).values;
    _client.lastRequestBody = utf8.decode(_body.toBytes());
    final error = _client.errorOnClose;
    if (error != null) throw error;
    final respond = _client.respond;
    if (respond != null) return respond(this);
    return _FakeHttpClientResponse(
      _client.statusCode,
      _client.responseBytes ?? utf8.encode(_client.responseBody),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this.statusCode, List<int> bytes) : _bytes = bytes;

  @override
  final int statusCode;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();
  final List<int> _bytes;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fake dart:io [HttpClient]. Configure [statusCode]/[responseBody] for the
/// happy path, or [errorOnClose] to make the request fail as if the socket
/// itself misbehaved (network error, timeout, ...).
class _FakeHttpClient implements HttpClient {
  int statusCode = 200;
  String responseBody = '{}';
  List<int>? responseBytes;
  Object? errorOnClose;
  Future<HttpClientResponse> Function(_FakeHttpClientRequest)? respond;

  String? method;
  Uri? requestedUri;
  Map<String, String> lastRequestHeaders = {};
  String lastRequestBody = '';

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    method = 'GET';
    requestedUri = url;
    return _FakeHttpClientRequest(this);
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    method = 'POST';
    requestedUri = url;
    return _FakeHttpClientRequest(this);
  }

  @override
  Future<HttpClientRequest> patchUrl(Uri url) async {
    method = 'PATCH';
    requestedUri = url;
    return _FakeHttpClientRequest(this);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AllowedSettingsStore extends AppSettingsStore {
  const _AllowedSettingsStore();

  @override
  Future<bool> isAllowedBaseUrl(String raw) async => true;
}

class _DisallowedSettingsStore extends AppSettingsStore {
  const _DisallowedSettingsStore();

  @override
  Future<bool> isAllowedBaseUrl(String raw) async => false;
}

void main() {
  test(
    'rapid request identities do not depend on platform clock resolution',
    () {
      final ids = List.generate(10000, (_) => mintRequestId());
      expect(ids.toSet(), hasLength(ids.length));
      expect(
        ids.every((id) => RegExp(r'^req_[0-9a-f]{32}$').hasMatch(id)),
        isTrue,
      );
    },
  );
  const baseUrl = 'http://127.0.0.1:8080';
  late _FakeHttpClient fakeClient;
  late BackendClient backend;

  setUp(() {
    fakeClient = _FakeHttpClient();
    backend = BackendClient(
      baseUrl: baseUrl,
      settingsStore: const _AllowedSettingsStore(),
      httpClientFactory: () => fakeClient,
    );
  });

  test('dream book reads only the requested character and archive', () async {
    fakeClient.responseBody = jsonEncode({'char_id': 'one', 'items': []});
    await backend.readDreamBook(token: 'offline', charId: 'one', offset: 20);
    expect(fakeClient.method, 'GET');
    expect(fakeClient.requestedUri!.path, '/dream/archive');
    expect(fakeClient.requestedUri!.queryParameters, {
      'char_id': 'one',
      'offset': '20',
      'limit': '20',
    });
    expect(
      fakeClient.lastRequestHeaders[HttpHeaders.authorizationHeader],
      'Bearer offline',
    );
    fakeClient.responseBody = jsonEncode({'char_id': 'one', 'dream_id': 'x'});
    await backend.readDreamBook(token: 'offline', charId: 'one', dreamId: 'x');
    expect(fakeClient.requestedUri!.path, '/dream/archive/x');
    expect(fakeClient.requestedUri!.queryParameters, {'char_id': 'one'});
    await expectLater(
      backend.readDreamBook(token: 'offline', charId: 'one', dreamId: 'y'),
      throwsFormatException,
    );
    await expectLater(
      backend.readDreamBook(token: 'offline', charId: 'other', dreamId: 'x'),
      throwsFormatException,
    );
    await expectLater(
      backend.readDreamBook(token: 'offline', charId: 'one', dreamId: '../x'),
      throwsFormatException,
    );
  });

  test(
    'dream transitions parse confirmation and preserve activity auth',
    () async {
      fakeClient.responseBody = jsonEncode({
        'closed_now': true,
        'archive_ok': true,
      });
      expect(
        (await backend.exitDream(token: 'mobile-token')).confirmedClosed,
        isTrue,
      );
      expect(fakeClient.method, 'POST');
      expect(fakeClient.requestedUri!.path, '/dream/exit');
      expect(
        fakeClient.lastRequestHeaders[HttpHeaders.authorizationHeader],
        'Bearer mobile-token',
      );
      fakeClient.responseBody = jsonEncode({
        'exited': false,
        'archive_ok': false,
      });
      expect(
        (await backend.dreamWake(token: 'mobile-token')).confirmedClosed,
        isFalse,
      );
      expect(fakeClient.requestedUri!.path, '/dream/wake');
      fakeClient.responseBody = jsonEncode({'ok': true, 'resumed': false});
      await expectLater(
        backend.dreamResume(token: 'mobile-token'),
        throwsA(isA<BackendException>()),
      );
    },
  );

  test(
    'calendar reads use scoped Bearer query and preserve unknown values',
    () async {
      fakeClient.responseBody = jsonEncode({
        'start': '2026-09-01',
        'end': '2026-09-30',
        'char_id': 'custom/character',
        'days': [
          {
            'date': '2026-09-01',
            'coverage': 'unavailable',
            'chat_rounds': null,
          },
        ],
        'totals_partial': true,
      });
      final result = await backend.fetchConversationCalendar(
        token: 'mobile-token',
        period: 'month',
        date: '2026-09-12',
        character: 'custom/character',
      );
      expect(fakeClient.requestedUri!.path, '/chat-log/stats/calendar');
      expect(
        fakeClient.requestedUri!.queryParameters['char_id'],
        'custom/character',
      );
      expect(fakeClient.requestedUri!.queryParameters['date'], '2026-09-12');
      expect(
        fakeClient.lastRequestHeaders['authorization'],
        'Bearer mobile-token',
      );
      expect(result.days.single.rounds, isNull);
    },
  );

  test(
    'dream assets come from backend catalogs and retain custom IDs',
    () async {
      fakeClient.responseBody = jsonEncode({
        'worlds': [
          'custom_world',
          {'id': 'garden', 'label': 'Garden'},
        ],
      });
      final worlds = await backend.loadDreamOptions(
        token: 'mobile-token',
        worlds: true,
      );
      expect(fakeClient.requestedUri, Uri.parse('$baseUrl/dream/worlds'));
      expect(
        fakeClient.lastRequestHeaders['authorization'],
        'Bearer mobile-token',
      );
      expect(worlds.map((o) => o.id), ['custom_world', 'garden']);
      expect(worlds.last.label, 'Garden');
      fakeClient.responseBody = jsonEncode({
        'presets': ['custom_preset'],
      });
      final presets = await backend.loadDreamOptions(
        token: 'mobile-token',
        worlds: false,
      );
      expect(fakeClient.requestedUri, Uri.parse('$baseUrl/dream/presets'));
      expect(presets.single.id, 'custom_preset');
    },
  );

  test(
    'dream patch uses plural presets and preserves backend context fields',
    () async {
      fakeClient.responseBody = jsonEncode({
        'settings': {
          'jailbreak_presets': ['one', 'two'],
          'world_layer': 'garden',
          'memory_access': 'card_only',
          'boundary_level': 'vague',
          'lucid_mode': 'non_lucid',
        },
      });
      final settings = await backend.updateDreamSettings(
        token: 'mobile-token',
        charId: 'char-b',
        jailbreakPresets: ['one', 'two'],
        memoryAccess: 'card_only',
      );
      expect(fakeClient.method, 'PATCH');
      expect(fakeClient.requestedUri, Uri.parse('$baseUrl/dream/settings'));
      expect(jsonDecode(fakeClient.lastRequestBody), {
        'char_id': 'char-b',
        'jailbreak_presets': ['one', 'two'],
        'memory_access': 'card_only',
      });
      expect(settings.jailbreakPresets, ['one', 'two']);
      expect(settings.worldLayer, 'garden');
      expect(settings.memoryAccess, 'card_only');
      expect(settings.boundaryLevel, 'vague');
      expect(settings.lucidMode, 'non_lucid');
    },
  );

  test(
    'T4.1 same token and text cannot move a receipt to another role session',
    () async {
      final temp = await Directory.systemTemp.createTemp('voice-scope-');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/voice.m4a');
      await file.writeAsBytes([1, 2, 3]);
      fakeClient.responseBody = jsonEncode({
        'text': 'hello',
        'audio_perception_id': 'receipt-a',
      });
      final a = voiceScope('session-a');
      await backend.transcribeAudio(
        filePath: file.path,
        token: 'same-token',
        scope: a,
        isCurrent: () => true,
      );
      fakeClient.responseBody = jsonEncode({'reply': 'ok'});
      await backend.sendChat(
        'hello',
        token: 'same-token',
        sessionId: 'session-b',
        voiceReceipt: backend.takeVoiceReceipt(
          'hello',
          scope: voiceScope('session-b', character: 'char-b'),
        ),
      );
      expect(
        jsonDecode(
          fakeClient.lastRequestBody,
        ).containsKey('audio_perception_id'),
        isFalse,
      );
      expect(backend.takeVoiceReceipt('hello', scope: a), 'receipt-a');
      expect(backend.takeVoiceReceipt('hello', scope: a), isNull);
    },
  );

  test(
    'T4.1 late A transcription cannot commit a receipt after switching to B',
    () async {
      final temp = await Directory.systemTemp.createTemp('voice-late-');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/voice.m4a');
      await file.writeAsBytes([1, 2, 3]);
      final entered = Completer<void>();
      final response = Completer<HttpClientResponse>();
      fakeClient.respond = (_) {
        entered.complete();
        return response.future;
      };
      var live = voiceScope('session-a');
      final a = live;
      final pending = backend.transcribeAudio(
        filePath: file.path,
        token: 'same-token',
        scope: a,
        isCurrent: () => a.matches(live),
      );
      await entered.future;
      live = voiceScope('session-b', character: 'char-b', generation: 2);
      fakeClient.respond = null;
      final rejected = expectLater(pending, throwsA(isA<BackendException>()));
      response.complete(
        _FakeHttpClientResponse(
          200,
          utf8.encode(
            jsonEncode({'text': 'hello', 'audio_perception_id': 'receipt-a'}),
          ),
        ),
      );
      await rejected;
      fakeClient.responseBody = jsonEncode({'reply': 'ok'});
      await backend.sendChat(
        'hello',
        token: 'same-token',
        sessionId: 'session-b',
      );
      expect(
        jsonDecode(
          fakeClient.lastRequestBody,
        ).containsKey('audio_perception_id'),
        isFalse,
      );
    },
  );

  test(
    'T4.1 reverse transcription completion keeps the newer receipt',
    () async {
      final temp = await Directory.systemTemp.createTemp('voice-order-');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/voice.m4a');
      await file.writeAsBytes([1, 2, 3]);
      final entered = [Completer<void>(), Completer<void>()];
      final responses = [
        Completer<HttpClientResponse>(),
        Completer<HttpClientResponse>(),
      ];
      var index = 0;
      fakeClient.respond = (_) {
        final n = index++;
        entered[n].complete();
        return responses[n].future;
      };
      final scope = voiceScope('session-a');
      final old = backend.transcribeAudio(
        filePath: file.path,
        token: 'same-token',
        scope: scope,
        isCurrent: () => true,
      );
      await entered[0].future;
      final newer = backend.transcribeAudio(
        filePath: file.path,
        token: 'same-token',
        scope: scope,
        isCurrent: () => true,
      );
      await entered[1].future;
      responses[1].complete(
        _FakeHttpClientResponse(
          200,
          utf8.encode(
            jsonEncode({
              'text': 'new text',
              'audio_perception_id': 'new-receipt',
            }),
          ),
        ),
      );
      expect(await newer, 'new text');
      final rejected = expectLater(old, throwsA(isA<BackendException>()));
      responses[0].complete(
        _FakeHttpClientResponse(
          200,
          utf8.encode(
            jsonEncode({
              'text': 'old text',
              'audio_perception_id': 'old-receipt',
            }),
          ),
        ),
      );
      await rejected;
      expect(backend.takeVoiceReceipt('new text', scope: scope), 'new-receipt');
    },
  );

  test(
    'T4.1 returning to A with a newer epoch cannot recover its old receipt',
    () async {
      final temp = await Directory.systemTemp.createTemp('voice-epoch-');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/voice.m4a');
      await file.writeAsBytes([1, 2, 3]);
      var live = voiceScope('session-a');
      final a = live;
      fakeClient.responseBody = jsonEncode({
        'text': 'hello',
        'audio_perception_id': 'old-a',
      });
      await backend.transcribeAudio(
        filePath: file.path,
        token: 'same-token',
        scope: a,
        isCurrent: () => a.matches(live),
      );
      live = voiceScope('session-b', character: 'char-b', generation: 2);
      live = voiceScope('session-a', generation: 3);
      expect(backend.takeVoiceReceipt('hello', scope: live), isNull);
      expect(backend.takeVoiceReceipt('hello', scope: a), isNull);
    },
  );

  test(
    'T4.1 expired cache and expired grant never dispatch a voice receipt',
    () async {
      var now = DateTime.utc(2026, 11, 26);
      backend = BackendClient(
        baseUrl: baseUrl,
        settingsStore: const _AllowedSettingsStore(),
        httpClientFactory: () => fakeClient,
        now: () => now,
      );
      final temp = await Directory.systemTemp.createTemp('voice-expiry-');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/voice.m4a');
      await file.writeAsBytes([1, 2, 3]);
      final scope = voiceScope('session-a');
      fakeClient.responseBody = jsonEncode({
        'text': 'hello',
        'audio_perception_id': 'receipt',
      });
      await backend.transcribeAudio(
        filePath: file.path,
        token: 'token',
        scope: scope,
        isCurrent: () => true,
      );
      now = now.add(const Duration(minutes: 5));
      expect(backend.takeVoiceReceipt('hello', scope: scope), isNull);
      fakeClient.method = null;
      final expired = VoiceInputScope(
        origin: baseUrl,
        generation: 1,
        grant: PresenceSessionGrant(
          sessionId: 'expired',
          charId: 'char-a',
          ownerId: 'fixture-owner',
          domain: 'reality',
          expiresAt: DateTime.utc(2000),
        ),
      );
      await expectLater(
        backend.transcribeAudio(
          filePath: file.path,
          token: 'token',
          scope: expired,
          isCurrent: () => true,
        ),
        throwsA(isA<BackendException>()),
      );
      expect(fakeClient.method, isNull);
    },
  );

  test('voice receipt is scoped to unchanged text and consumed once', () async {
    final temp = await Directory.systemTemp.createTemp('voice-receipt-');
    final file = File('${temp.path}/voice.m4a');
    await file.writeAsBytes([1, 2, 3]);
    try {
      fakeClient.responseBody = jsonEncode({
        'text': 'hello',
        'audio_perception_id': 'receipt',
      });
      expect(
        await backend.transcribeAudio(
          filePath: file.path,
          token: 'tok-1',
          scope: voiceScope('sess-a'),
          isCurrent: () => true,
        ),
        'hello',
      );
      expect(fakeClient.lastRequestHeaders['X-Presence-Session'], 'sess-a');
      fakeClient.responseBody = jsonEncode({'reply': 'ok'});
      await backend.sendChat(
        'hello',
        token: 'tok-1',
        voiceReceipt: backend.takeVoiceReceipt(
          'hello',
          scope: voiceScope('sess-a'),
        ),
      );
      expect(
        jsonDecode(fakeClient.lastRequestBody)['audio_perception_id'],
        'receipt',
      );
      await backend.sendChat('hello', token: 'tok-1');
      expect(
        jsonDecode(
          fakeClient.lastRequestBody,
        ).containsKey('audio_perception_id'),
        isFalse,
      );
      fakeClient.responseBody = jsonEncode({
        'text': 'hello',
        'audio_perception_id': 'receipt',
      });
      await backend.transcribeAudio(
        filePath: file.path,
        token: 'tok-1',
        scope: voiceScope('sess-a'),
        isCurrent: () => true,
      );
      fakeClient.responseBody = jsonEncode({'reply': 'ok'});
      await backend.sendChat(
        'edited',
        token: 'tok-1',
        voiceReceipt: backend.takeVoiceReceipt(
          'edited',
          scope: voiceScope('sess-a'),
        ),
      );
      expect(
        jsonDecode(
          fakeClient.lastRequestBody,
        ).containsKey('audio_perception_id'),
        isFalse,
      );
    } finally {
      await temp.delete(recursive: true);
    }
  });

  group('base url 拼接与鉴权前置检查', () {
    test(
      'GET requests hit baseUrl + path with a Bearer token header',
      () async {
        fakeClient.responseBody = jsonEncode({'entries': []});
        await backend.loadGardenState(token: 'tok-1', charId: 'char-b');

        expect(fakeClient.method, 'GET');
        expect(
          fakeClient.requestedUri,
          Uri.parse('$baseUrl/garden/state?char_id=char-b'),
        );
        expect(fakeClient.lastRequestHeaders['authorization'], 'Bearer tok-1');
      },
    );

    test('POST requests send a JSON body to the expected path', () async {
      fakeClient.responseBody = jsonEncode({'reply': 'hi'});
      await backend.sendChat('hello', token: 'tok-1');

      expect(fakeClient.method, 'POST');
      expect(fakeClient.requestedUri, Uri.parse('$baseUrl/mobile/chat'));
      expect(jsonDecode(fakeClient.lastRequestBody), {'message': 'hello'});
    });

    test('chat media downloads authenticated bytes by sha256', () async {
      const digest =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      fakeClient.responseBytes = [137, 80, 78, 71];
      final bytes = await backend.downloadChatMedia(digest, token: 'tok-1');
      expect(bytes, Uint8List.fromList([137, 80, 78, 71]));
      expect(fakeClient.method, 'GET');
      expect(fakeClient.requestedUri, Uri.parse('$baseUrl/chat/media/$digest'));
      expect(
        fakeClient.lastRequestHeaders[HttpHeaders.authorizationHeader],
        'Bearer tok-1',
      );
    });

    test(
      'chat media rejects an invalid fingerprint before any request',
      () async {
        await expectLater(
          backend.downloadChatMedia('not-a-hash', token: 'tok-1'),
          throwsA(
            isA<BackendException>().having(
              (e) => e.message,
              'message',
              '媒体指纹不合法',
            ),
          ),
        );
        expect(fakeClient.requestedUri, isNull);
      },
    );

    test('chat media surfaces an irrecoverable 410', () async {
      const digest =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      fakeClient.statusCode = 410;
      fakeClient.responseBody = jsonEncode({'detail': '媒体文件已不可恢复'});
      await expectLater(
        backend.downloadChatMedia(digest, token: 'tok-1'),
        throwsA(
          isA<BackendException>()
              .having((e) => e.statusCode, 'statusCode', 410)
              .having((e) => e.message, 'message', '媒体文件已不可恢复'),
        ),
      );
    });

    test('an empty token is rejected before any request is made', () async {
      await expectLater(
        backend.loadGardenState(token: ''),
        throwsA(
          isA<BackendException>().having(
            (e) => e.message,
            'message',
            'Please enter an access credential first',
          ),
        ),
      );
      expect(fakeClient.requestedUri, isNull);
    });

    test(
      'an untrusted base url is rejected before any request is made',
      () async {
        final untrusted = BackendClient(
          baseUrl: baseUrl,
          settingsStore: const _DisallowedSettingsStore(),
          httpClientFactory: () => fakeClient,
        );
        await expectLater(
          untrusted.loadGardenState(token: 'tok-1'),
          throwsA(
            isA<BackendException>().having(
              (e) => e.message,
              'message',
              'Backend origin is not trusted',
            ),
          ),
        );
        expect(fakeClient.requestedUri, isNull);
      },
    );

    test('whoami without session_scope is unsupported', () async {
      fakeClient.responseBody = jsonEncode({
        'label': 'mobile',
        'scopes': ['chat'],
      });
      final capability = await backend.loadSessionScopeCapability(
        token: 'tok-1',
      );
      expect(fakeClient.requestedUri!.path, '/auth/whoami');
      expect(capability.supported, isFalse);
    });

    test('createPresenceSession posts Reality bind and parses grant', () async {
      fakeClient.statusCode = 201;
      fakeClient.responseBody = jsonEncode({
        'session_id': 'pss_fixture',
        'char_id': 'char-b',
        'owner_id': 'owner',
        'domain': 'reality',
        'expires_at': 1770000000,
      });
      final grant = await backend.createPresenceSession(
        token: 'tok-1',
        charId: 'char-b',
      );
      expect(fakeClient.method, 'POST');
      expect(fakeClient.requestedUri!.path, '/v1/sessions');
      expect(jsonDecode(fakeClient.lastRequestBody), {
        'char_id': 'char-b',
        'domain': 'reality',
      });
      expect(grant.sessionId, 'pss_fixture');
      expect(grant.charId, 'char-b');
    });

    test('createPresenceSession without char_id fails loud and sends nothing', () async {
      // 附带工单 B：没带 char_id 的建会话在客户端就拦下并回 character_unavailable
      // 真因，绝不发出注定被后端拒绝的请求，更不许退化成笼统的「连不上」。
      await expectLater(
        backend.createPresenceSession(token: 'fixture-token', charId: '  '),
        throwsA(isA<BackendException>()
            .having((e) => e.message, 'message', 'character_unavailable')),
      );
      expect(fakeClient.requestedUri, isNull);
    });

    test('scoped chat attaches session header and request_id', () async {
      fakeClient.responseBody = jsonEncode({
        'reply': 'ok',
        'emotion': 'neutral',
        'msg_id': 'msg-1',
        'turn_id': 'turn-1',
      });
      await backend.sendChat(
        'hello',
        token: 'tok-1',
        sessionId: 'pss_fixture',
        requestId: 'req_fixture',
      );
      expect(fakeClient.requestedUri!.path, '/mobile/chat');
      expect(
        fakeClient.lastRequestHeaders['x-presence-session'] ??
            fakeClient.lastRequestHeaders['X-Presence-Session'],
        'pss_fixture',
      );
      expect(
        jsonDecode(fakeClient.lastRequestBody)['request_id'],
        'req_fixture',
      );
      expect(
        jsonDecode(fakeClient.lastRequestBody).containsKey('char_id'),
        isFalse,
      );
    });

    test('chat without a session does not mint request_id', () async {
      fakeClient.responseBody = jsonEncode({
        'reply': 'ok',
        'emotion': 'neutral',
      });
      await backend.sendChat('hello', token: 'tok-1');
      expect(
        fakeClient.lastRequestHeaders.keys
            .map((key) => key.toLowerCase())
            .contains('x-presence-session'),
        isFalse,
      );
      expect(
        jsonDecode(fakeClient.lastRequestBody).containsKey('request_id'),
        isFalse,
      );
    });

    test('in-flight chat is an error, not a success reply', () async {
      fakeClient.statusCode = 202;
      fakeClient.responseBody = jsonEncode({'detail': 'in_flight'});
      await expectLater(
        backend.sendChat(
          'hello',
          token: 'tok-1',
          sessionId: 'pss_fixture',
          requestId: 'req_fixture',
        ),
        throwsA(
          isA<BackendException>()
              .having((e) => e.statusCode, 'statusCode', 202)
              .having((e) => e.message, 'message', 'in_flight')
              .having((e) => e.isInFlight, 'isInFlight', isTrue),
        ),
      );
    });

    test(
      'legacy chat-log query is omitted when a session header is present',
      () async {
        fakeClient.responseBody = jsonEncode({'dates': []});
        await backend.loadChatLogDates(
          token: 'tok-1',
          sessionId: 'pss_fixture',
          characterId: 'char-b',
        );
        expect(fakeClient.requestedUri!.path, '/chat-log/dates');
        expect(fakeClient.requestedUri!.query, isEmpty);
        expect(
          fakeClient.lastRequestHeaders['x-presence-session'] ??
              fakeClient.lastRequestHeaders['X-Presence-Session'],
          'pss_fixture',
        );
      },
    );
  });

  group('正常 JSON 解析', () {
    test(
      'a 200 response with a JSON object body parses into the model',
      () async {
        fakeClient.responseBody = jsonEncode({
          'entries': [
            {'date': '2026-07-01'},
          ],
        });
        final state = await backend.loadGardenState(token: 'tok-1');
        expect(state, isNotNull);
      },
    );

    test(
      'a 200 response whose body is not a JSON object is rejected',
      () async {
        fakeClient.responseBody = jsonEncode([1, 2, 3]);
        await expectLater(
          backend.loadGardenState(token: 'tok-1'),
          throwsA(
            isA<BackendException>().having(
              (e) => e.message,
              'message',
              '后端返回格式不是 JSON object',
            ),
          ),
        );
      },
    );
  });

  group('非 200 走错误提取', () {
    test(
      'a non-2xx response throws a BackendException carrying the status and detail',
      () async {
        fakeClient.statusCode = 403;
        fakeClient.responseBody = jsonEncode({
          'detail': 'insufficient scope, need: hardware',
        });
        await expectLater(
          backend.loadGardenState(token: 'tok-1'),
          throwsA(
            isA<BackendException>()
                .having((e) => e.statusCode, 'statusCode', 403)
                .having(
                  (e) => e.message,
                  'message',
                  'token 权限不足：insufficient scope, need: hardware',
                ),
          ),
        );
      },
    );

    test('a 401 response reports the invalid-token message', () async {
      fakeClient.statusCode = 401;
      fakeClient.responseBody = '{}';
      await expectLater(
        backend.loadGardenState(token: 'tok-1'),
        throwsA(
          isA<BackendException>().having(
            (e) => e.message,
            'message',
            'token 无效，请检查系统设置里的 token',
          ),
        ),
      );
    });
  });

  group('超时/网络异常路径', () {
    test(
      'a socket error surfaces as the "can\'t reach backend" message',
      () async {
        fakeClient.errorOnClose = const SocketException('connection refused');
        await expectLater(
          backend.loadGardenState(token: 'tok-1'),
          throwsA(
            isA<BackendException>().having(
              (e) => e.message,
              'message',
              '无法连接服务器，请检查网络或代理设置',
            ),
          ),
        );
      },
    );

    test(
      'network81 transport failures report the stage without private details',
      () async {
        for (final failure in <Exception, String>{
          const SocketException("Failed host lookup: 'private'"): 'DNS',
          const HandshakeException('private'): 'TLS',
          const HttpException('private'): 'HTTP',
        }.entries) {
          fakeClient.errorOnClose = failure.key;
          await expectLater(
            backend.loadGardenState(token: 'tok-1'),
            throwsA(
              isA<BackendException>().having(
                (e) => e.message,
                'message',
                allOf(contains(failure.value), isNot(contains('private'))),
              ),
            ),
          );
        }
      },
    );

    test('a timeout surfaces as the timeout message', () async {
      fakeClient.errorOnClose = TimeoutException('mock timeout');
      await expectLater(
        backend.loadGardenState(token: 'tok-1'),
        throwsA(
          isA<BackendException>().having((e) => e.message, 'message', '后端响应超时'),
        ),
      );
    });

    test(
      'a body that is not valid JSON surfaces as the malformed-JSON message',
      () async {
        fakeClient.responseBody = 'not json';
        await expectLater(
          backend.loadGardenState(token: 'tok-1'),
          throwsA(
            isA<BackendException>().having(
              (e) => e.message,
              'message',
              '后端返回不是有效 JSON',
            ),
          ),
        );
      },
    );
  });
}
