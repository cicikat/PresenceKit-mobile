import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/controllers/memory_controller.dart';
import 'package:presencekit_mobile/controllers/studio_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/memory_models.dart';
import 'package:presencekit_mobile/models/session_scope.dart';
import 'package:presencekit_mobile/models/studio_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/widgets/chat_widgets.dart';
import 'package:presencekit_mobile/widgets/life_hub_page.dart';
import 'package:presencekit_mobile/widgets/studio/studio_hub_page.dart';
import 'package:presencekit_mobile/widgets/studio/studio_space_detail_page.dart';

class _RealHttp extends HttpOverrides {}

class _AllowedStore extends AppSettingsStore {
  @override
  Future<bool> isAllowedBaseUrl(String raw) async => true;

  @override
  Future<List<PendingMobileEnvelope>> peekPendingMobileEnvelopes({
    String? origin,
    String? owner,
    String? charId,
  }) async => const [];

  @override
  Future<void> ackPendingMobileEnvelopes(
    List<PendingMobileEnvelope> items, {
    String? origin,
    String? owner,
    String? charId,
  }) async {}

  @override
  Future<bool> isBackgroundNotificationServiceRunning() async => false;

  @override
  Future<int?> loadLastAckedMobileSeq() async => null;

  @override
  Future<List<String>> loadSeenMobileMessageIds() async => const [];
}

class _FakeWidgetBackend extends BackendClient {
  _FakeWidgetBackend()
    : super(baseUrl: 'http://127.0.0.1:8080', settingsStore: _AllowedStore());

  @override
  Future<List<StudioSpace>?> fetchStudioSpaces({
    required String token,
    String? charId,
  }) async => const [
    StudioSpace(
      id: 'sp-1',
      title: '夜谈画板',
      layout: 'canvas',
      itemCount: 2,
    ),
  ];

  @override
  Future<StudioSpace?> fetchStudioSpace({
    required String token,
    required String spaceId,
    String? charId,
  }) async => StudioSpace(
    id: spaceId,
    title: spaceId,
    items:
        (await fetchStudioItems(
          token: token,
          spaceId: spaceId,
          charId: charId,
        )) ??
        [],
  );

  @override
  Future<List<StudioItem>?> fetchStudioItems({
    required String token,
    String? spaceId,
    String? charId,
  }) async {
    if (spaceId == 'sp-1') {
      return const [
        StudioItem(
          id: 'n-1',
          kind: 'note',
          title: '今晚一起看星星',
          data: {'text': '今晚一起看星星'},
        ),
        StudioItem(
          id: 'w-1',
          kind: 'widget',
          title: '待办清单',
          data: {
            'kind': 'structured',
            'value': [
              {'text': '买桂花糕', 'done': true},
            ],
          },
        ),
      ];
    }
    return const [
      StudioItem(
        id: 'self:notes/plan.md',
        kind: 'self_ref',
        ref: 'notes/plan.md',
        title: 'plan.md',
      ),
    ];
  }

  @override
  Future<StudioSelfItemContent> fetchStudioSelfItem({
    required String token,
    required String path,
    String? charId,
  }) async => const StudioSelfItemContent(
    path: 'notes/plan.md',
    content: '一起写完这首诗',
    size: 21,
  );

  @override
  Future<List<MemorySummary>> loadPrivateMemories({
    required String token,
    required String ownerId,
    String? charId,
    String? sessionId,
  }) async => [
    MemorySummary(
      id: 'mid-term:m-1',
      summary: '刚才一起聊了晚饭吃什么',
      source: 'mid-term',
      at: DateTime(2026, 12, 6, 19),
    ),
    MemorySummary(
      id: 'episodic:ep-1',
      summary: '上次约定周末一起去江边散步',
      source: 'episodic',
      at: DateTime(2026, 12, 5, 18),
    ),
  ];

  @override
  Future<TodayMoments> loadTodayMoments({
    required String token,
    String? charId,
    String? sessionId,
  }) async => TodayMoments(
    date: '2026-12-06',
    moments: [
      TodayMoment(
        kind: 'space',
        title: '夜谈画板',
        summary: '更新了创作空间',
        ref: 'sp-1',
        at: DateTime(2026, 12, 6, 12),
      ),
    ],
  );
}

void main() {
  test(
    'studio API fetches space detail from /spaces/{id} and library artifacts+self_items with char_id',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <String>[];
      server.listen((request) async {
        await request.drain<void>();
        requests.add('${request.method} ${request.uri}');
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/spaces') {
          request.response.write(
            jsonEncode({
              'spaces': [
                {
                  'id': 'sp-1',
                  'name': '夜谈画板',
                  'layout': 'canvas',
                  'item_count': 2,
                },
              ],
            }),
          );
        } else if (request.uri.path == '/spaces/sp-1') {
          request.response.write(
            jsonEncode({
              'id': 'sp-1',
              'name': '夜谈画板',
              'layout': 'canvas',
              'items': [
                {
                  'id': 'n-1',
                  'type': 'note',
                  'data': {'text': '今晚一起看星星'},
                },
                {
                  'id': 'w-1',
                  'type': 'widget',
                  'title': '待办清单',
                  'data': {
                    'kind': 'structured',
                    'value': [
                      {'text': '买桂花糕', 'done': true},
                      {'text': '带相机', 'done': false},
                    ],
                  },
                },
              ],
            }),
          );
        } else if (request.uri.path == '/studio/library') {
          request.response.write(
            jsonEncode({
              'artifacts': [
                {
                  'id': '0123456789abcdef0123456789abcdef',
                  'filename': 'sketch.png',
                  'mime': 'image/png',
                  'size': 128,
                  'previewable': true,
                },
              ],
              'self_items': [
                {
                  'path': 'notes/plan.md',
                  'kind': 'file',
                  'size': 42,
                  'previewable': true,
                },
              ],
            }),
          );
        } else if (request.uri.path == '/studio/self-item') {
          request.response.write(
            jsonEncode({
              'path': 'notes/plan.md',
              'content': '一起写完这首诗',
              'size': 42,
            }),
          );
        } else {
          request.response.statusCode = 404;
          request.response.write('{}');
        }
        await request.response.close();
      });

      final backend = BackendClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        settingsStore: _AllowedStore(),
        httpClientFactory: () =>
            HttpOverrides.runWithHttpOverrides(() => HttpClient(), _RealHttp()),
      );
      try {
        final spaces = await backend.fetchStudioSpaces(
          token: 'tok',
          charId: 'char-a',
        );
        expect(spaces, hasLength(1));
        expect(spaces!.single.title, '夜谈画板');
        expect(spaces.single.itemCount, 2);

        final items = await backend.fetchStudioItems(
          token: 'tok',
          spaceId: 'sp-1',
          charId: 'char-a',
        );
        expect(items, hasLength(2));
        expect(items!.first.noteText, '今晚一起看星星');
        expect(items.last.asChecklist(), hasLength(2));

        final library = await backend.fetchStudioItems(
          token: 'tok',
          charId: 'char-a',
        );
        expect(library, hasLength(2));
        expect(
          library!.map((e) => e.title),
          containsAll(['sketch.png', 'plan.md']),
        );

        final selfItem = await backend.fetchStudioSelfItem(
          token: 'tok',
          path: 'notes/plan.md',
          charId: 'char-a',
        );
        expect(selfItem.content, '一起写完这首诗');

        expect(
          requests,
          containsAll([
            'GET /spaces?char_id=char-a',
            'GET /spaces/sp-1?char_id=char-a',
            'GET /studio/library?char_id=char-a',
            'GET /studio/self-item?path=notes%2Fplan.md&char_id=char-a',
          ]),
        );
      } finally {
        backend.resetConnectionPool();
        await server.close(force: true);
      }
    },
  );

  test(
    'memory API loads merged mid-term/episodic summaries and today moments with char_id',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <String>[];
      server.listen((request) async {
        await request.drain<void>();
        requests.add('${request.method} ${request.uri}');
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/memory/owner-1/mid-term') {
          request.response.write(
            jsonEncode({
              'events': [
                {
                  'mid_id': 'm-1',
                  'summary': '刚才一起聊了晚饭吃什么',
                  'ts': 1796500000,
                },
              ],
            }),
          );
        } else if (request.uri.path == '/memory/owner-1/episodic') {
          request.response.write(
            jsonEncode({
              'entries': [
                {
                  'id': 'ep-1',
                  'narrative_summary': '上次约定周末一起去江边散步',
                  'occurred_at': 1796400000,
                },
              ],
            }),
          );
        } else if (request.uri.path == '/moments/today') {
          request.response.write(
            jsonEncode({
              'date': '2026-12-06',
              'moments': [
                {
                  'kind': 'space',
                  'at': '2026-12-06T12:00:00+0800',
                  'title': '夜谈画板',
                  'summary': '更新了创作空间',
                  'ref': 'sp-1',
                },
              ],
            }),
          );
        } else {
          request.response.statusCode = 404;
          request.response.write('{}');
        }
        await request.response.close();
      });

      final backend = BackendClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        settingsStore: _AllowedStore(),
        httpClientFactory: () =>
            HttpOverrides.runWithHttpOverrides(() => HttpClient(), _RealHttp()),
      );
      try {
        final memories = await backend.loadPrivateMemories(
          token: 'tok',
          ownerId: 'owner-1',
          charId: 'char-a',
          sessionId: 'sess-1',
        );
        expect(memories, hasLength(2));
        expect(memories.first.summary, '刚才一起聊了晚饭吃什么');
        expect(memories.last.summary, '上次约定周末一起去江边散步');

        final moments = await backend.loadTodayMoments(
          token: 'tok',
          charId: 'char-a',
          sessionId: 'sess-1',
        );
        expect(moments.moments, hasLength(1));
        expect(moments.moments.single.title, '夜谈画板');
        expect(
          requests,
          containsAll([
            'GET /memory/owner-1/mid-term?char_id=char-a',
            'GET /memory/owner-1/episodic?char_id=char-a',
            'GET /moments/today?char_id=char-a',
          ]),
        );
      } finally {
        backend.resetConnectionPool();
        await server.close(force: true);
      }
    },
  );

  testWidgets('StudioHubPage opens space detail and renders note, checklist, and self item', (
    tester,
  ) async {
    final backend = _FakeWidgetBackend();
    final controller = StudioController(
      backend: () => backend,
      token: () => 'tok',
      charId: () => 'char-a',
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StudioHubPage(c: YxPalette.light, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('夜谈画板'), findsOneWidget);
    await tester.tap(find.text('夜谈画板'));
    await tester.pumpAndSettle();

    expect(find.byType(StudioSpaceDetailPage), findsOneWidget);
    expect(find.text('今晚一起看星星'), findsAtLeastNWidgets(1));
    expect(find.text('待办清单'), findsOneWidget);
    expect(find.text('买桂花糕'), findsOneWidget);
  });

  testWidgets('LifeHubPage displays merged memories, moments, and diary note', (
    tester,
  ) async {
    final backend = _FakeWidgetBackend();
    final controller = MemoryController(
      backend: () => backend,
      token: () => 'tok',
      charId: () => 'char-a',
      ownerId: () => 'owner-1',
      resolveSession: ({required String charId, bool force = false}) async =>
          PresenceSessionGrant(
            sessionId: 'sess-1',
            charId: charId,
            ownerId: 'owner-1',
            domain: 'reality',
          ),
      loadDiaryList: () async => const [
        DiaryListItem(
          date: '2026-12-06',
          title: '今天风很轻',
          emotion: null,
          feeling: '今天风很轻。想一直陪在你身边。',
        ),
      ],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LifeHubPage(
            c: YxPalette.light,
            onRoute: (_) {},
            moodSummary: '',
            memoryController: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('今天风很轻。'), findsOneWidget);
    expect(find.text('夜谈画板'), findsOneWidget);
    expect(find.text('刚才一起聊了晚饭吃什么'), findsOneWidget);
    expect(find.text('上次约定周末一起去江边散步'), findsOneWidget);
  });

  test('404 session_not_found invalidates grant so next retry rebinds and succeeds', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var sessionSeq = 0;
    final validSessions = <String>{};
    final serverLog = <String>[];
    server.listen((request) async {
      await request.drain<void>();
      serverLog.add('${request.method} ${request.uri.path} sid=${request.headers.value('x-presence-session')}');
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/v1/sessions') {
        sessionSeq++;
        final issued = 'sess-$sessionSeq';
        validSessions.add(issued);
        request.response.statusCode = 201;
        request.response.write(
          jsonEncode({
            'session_id': issued,
            'char_id': 'char-a',
            'owner_id': 'owner',
            'domain': 'reality',
          }),
        );
      } else if (request.uri.path == '/mobile/chat') {
        final sid = request.headers.value('x-presence-session');
        if (sid == null || !validSessions.contains(sid)) {
          request.response.statusCode = 404;
          request.response.write(jsonEncode({'detail': 'session_not_found'}));
        } else {
          request.response.write(
            jsonEncode({'reply': '收到啦', 'turn_id': 'turn-1'}),
          );
        }
      } else if (request.uri.path == '/chat-log/dates') {
        request.response.write(jsonEncode({'dates': []}));
      } else if (request.uri.path == '/mobile/activate') {
        request.response.write(jsonEncode({'ok': true, 'active': true}));
      } else if (request.uri.path == '/mobile/poll') {
        request.response.write(
          jsonEncode({'ok': true, 'active': true, 'messages': []}),
        );
      } else {
        request.response.write('{}');
      }
      await request.response.close();
    });

    final settings = _AllowedStore();
    final backend = BackendClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      settingsStore: settings,
      httpClientFactory: () =>
          HttpOverrides.runWithHttpOverrides(() => HttpClient(), _RealHttp()),
    );
    PresenceSessionGrant? cachedGrant = const PresenceSessionGrant(
      sessionId: 'sess-stale',
      charId: 'char-a',
      ownerId: 'owner',
      domain: 'reality',
    );
    Future<PresenceSessionGrant>? inFlightBind;
    final chat = ChatController(
      backend: () => backend,
      token: () => 'tok',
      settings: SettingsStore(settings),
      relay: RelayStatusService(settings),
      deliveryOrigin: () => backend.baseUrl,
      deliveryOwner: () => 'owner',
      deliveryCharId: () => 'char-a',
      onSessionInvalidated: () {
        cachedGrant = null;
        inFlightBind = null;
      },
      resolvePresenceSession: ({required String charId, bool force = false}) async {
        if (!force && cachedGrant != null) return cachedGrant;
        inFlightBind ??= backend
            .createPresenceSession(token: 'tok', charId: charId)
            .then((grant) {
              cachedGrant = grant;
              return grant;
            })
            .whenComplete(() => inFlightBind = null);
        return inFlightBind!;
      },
    );
    try {
      await chat.send('hello');
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (!chat.sending && chat.sent.any((m) => m.role == 'you' && m.failed)) {
          break;
        }
      }
      final failed = chat.sent.singleWhere((m) => m.role == 'you');
      expect(failed.failed, isTrue);
      expect(chat.canRetryMessage(failed), isTrue);

      chat.retryMessage(failed);
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (chat.sent.any((m) => m.role == 'him' && m.text == '收到啦')) {
          break;
        }
      }
      expect(chat.sent.any((m) => m.role == 'him' && m.text == '收到啦'), isTrue);
      expect(validSessions.contains(cachedGrant?.sessionId), isTrue);
    } finally {
      chat.dispose();
      backend.resetConnectionPool();
      await server.close(force: true);
    }
  });

  testWidgets('Pending message opens delivery details without a second spinner', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: YouMessage(
            c: YxPalette.light,
            time: '12:00',
            text: 'in flight',
            prefs: const YxPrefs(),
            pending: true,
            onDeliveryDetails: () => opened = true,
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('in flight'));
    expect(opened, isTrue);
    expect(find.byIcon(Icons.error), findsNothing);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: YouMessage(
            c: YxPalette.light,
            time: '12:00',
            text: 'uncertain',
            prefs: const YxPrefs(),
            uncertain: true,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.help_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.error), findsNothing);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });
}
