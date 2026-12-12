import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/controllers/phone_usage_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/phone_usage.dart';
import 'package:presencekit_mobile/models/session_scope.dart';
import 'package:presencekit_mobile/services/phone_usage_bridge.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/platform_settings_channel.dart';
import 'package:presencekit_mobile/widgets/ambient_permissions.dart';
import 'package:presencekit_mobile/widgets/capability/capability_sheet.dart';
import 'package:presencekit_mobile/models/background_status.dart';
import 'package:presencekit_mobile/models/capability_status.dart';

class _Trusted extends AppSettingsStore {
  @override
  Future<bool> isAllowedBaseUrl(String raw) async =>
      Uri.parse(raw).host == '127.0.0.1';
}

class _Http extends HttpOverrides {
  HttpClient open() => super.createHttpClient(null);
}

class _Backend extends BackendClient {
  _Backend()
    : super(baseUrl: 'http://127.0.0.1:8000', settingsStore: _Trusted());
  int revision = 29;
  int? fail;
  String? wrong;
  var policy = const PhoneUsagePolicy().json;
  final calls = <String>[];
  final entries = <UsageMap>[];
  @override
  Future<PresenceSessionGrant> createPresenceSession({
    required String token,
    required String charId,
  }) async => PresenceSessionGrant(
    sessionId: 'sid-$charId',
    charId: wrong ?? charId,
    ownerId: 'owner',
    domain: 'reality',
  );
  @override
  Future<UsageMap> phoneUsage({
    required String token,
    required String sessionId,
    required bool Function() canDispatch,
    String method = 'GET',
    UsageMap? body,
  }) async {
    if (!canDispatch()) throw StateError('aborted');
    calls.add(method);
    if (fail != null) throw BackendException('synthetic', statusCode: fail);
    if (method == 'PATCH') {
      if (body!['revision'] != revision) {
        throw const BackendException('conflict', statusCode: 409);
      }
      policy = body['policy'];
      revision += 47;
    }
    if (method == 'POST') entries.add(body!);
    return {
      'version': 1,
      'char_id': sessionId.substring(4),
      'revision': revision,
      'policy': policy,
      'status': entries.isEmpty ? 'unknown' : 'available',
      'received_at': entries.isEmpty ? null : 1700000000,
    };
  }
}

const _aggregate = {
  'observed_at': 1700000000,
  'start_at': 1699700000,
  'timezone': 'Asia/Shanghai',
  'covered_days': 2,
  'period_days': 4,
  'interactive_seconds': 420,
  'sessions': 6,
  'mixed_timezone': false,
  'top': [
    {
      'category': 'reading',
      'seconds': 200,
      'alias': 'Reader',
      'raw': 'NEVER_SEND',
    },
  ],
};
const _summary = {
  'recent': {
    'status': 'available',
    'observed_at': 1700000000,
    'category': 'reading',
    'alias': 'Reader',
    'previous_category': 'media',
    'previous_alias': 'NotAllowed',
    'continuous_seconds': 240,
    'packageName': 'NEVER_SEND',
    'raw': 'NEVER_SEND',
    'transition': 'switched',
  },
  'week': _aggregate,
  'month': _aggregate,
};

class _Native {
  final calls = <String>[];
  final state = <String, String>{};
  final prefs = <String, UsageMap>{};
  bool granted = true;
  bool supportsMonitor = false, notices = true, running = false;
  Completer<void>? gate, entered;
  Future<Object?> call(MethodCall call) async {
    calls.add(call.method);
    final args = call.arguments as Map;
    final key = args['scope'] as String;
    expectSync(key, matches(RegExp('^[a-f0-9]{64}\$')));
    if (call.method == 'saveState') state[key] = args['state'];
    if (call.method == 'loadState' || call.method == 'saveState') {
      return {'state': state[key]};
    }
    if (call.method == 'configure') prefs[key] = UsageMap.from(args);
    if (call.method == 'startMonitoring') {
      running =
          granted &&
          notices &&
          supportsMonitor &&
          prefs[key]?['review'] == true;
      return {'started': running};
    }
    if (call.method == 'stopMonitoring') running = false;
    if (call.method == 'clear') prefs.remove(key);
    if (call.method == 'sample' && gate != null) {
      entered!.complete();
      await gate!.future;
      gate = null;
    }
    return {
      'supported': true,
      'granted': granted,
      'enabled': false,
      'continuous_supported': supportsMonitor,
      'notification_allowed': notices,
      'continuous_running': running,
      ...?prefs[key],
      if (call.method == 'sample') 'summary': _summary,
      if (call.method == 'apps')
        'apps': [
          {'id': 'local-only', 'label': 'Local App'},
        ],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Backend backend;
  late _Native native;
  late PhoneUsageController ctl;
  late String char;
  bool foreground = true;
  PhoneUsageController create() => PhoneUsageController(
    backend: () => backend,
    token: () => 'fixture',
    owner: () => 'owner',
    character: () => char,
    foreground: () => foreground,
  );
  setUp(() {
    PlatformSettingsChannel.debugForceChannelAvailable = true;
    backend = _Backend();
    native = _Native();
    char = 'alice';
    foreground = true;
    messenger.setMockMethodCallHandler(PhoneUsageBinding.channel, native.call);
    messenger.setMockMethodCallHandler(
      PlatformSettingsChannel.channel,
      (call) async => switch (call.method) {
        'getAmbientSettings' => {
          'usageGranted': native.granted,
          'usageSupported': true,
          'lightSupported': true,
          'motionSupported': true,
        },
        'readBatteryStatus' => {'percent': 60},
        _ => null,
      },
    );
    ctl = create();
  });
  tearDown(() {
    ctl.dispose();
    PlatformSettingsChannel.debugForceChannelAvailable = false;
    messenger.setMockMethodCallHandler(PhoneUsageBinding.channel, null);
    messenger.setMockMethodCallHandler(PlatformSettingsChannel.channel, null);
  });
  Future<void> allow([UsageMap patch = const {'read': true}]) async {
    await ctl.refresh(inspect: true);
    await ctl.change(ctl.scope, {'enabled': true, ...patch});
    await ctl.refresh(inspect: true);
  }

  Future<void> event(String kind, String? scope) async {
    final response = Completer<void>();
    const codec = StandardMethodCodec();
    await messenger.handlePlatformMessage(
      PhoneUsageBinding.channel.name,
      codec.encodeMethodCall(MethodCall(kind, scope)),
      (reply) {
        if (reply != null) codec.decodeEnvelope(reply);
        response.complete();
      },
    );
    await response.future;
  }

  test(
    'only a started session reads on background ticks, never raw identities',
    () async {
      native.supportsMonitor = true;
      await ctl.refresh(inspect: true);
      await ctl.enableAll(ctl.scope!);
      await ctl.refresh(inspect: true);
      expect(ctl.allEnabled, isTrue);
      expect(ctl.monitoring, isTrue);
      final scope = ctl.scope!;
      backend.entries.clear();
      foreground = false;
      ctl.pause();
      await event('tick', 'wrong-scope');
      expect(backend.entries, isEmpty);
      await event('tick', scope);
      final payload = backend.entries.single;
      expect(payload['recent']['category'], 'reading');
      expect(payload['recent']['transition'], 'switched');
      expect(payload.containsKey('month'), isTrue);
      expect(jsonEncode(payload), isNot(contains('NEVER_SEND')));
      expect(jsonEncode(payload), isNot(contains('alias')));
      expect(jsonEncode(payload), isNot(contains('Reader')));
      native.running = false;
      native.granted = false;
      await event('revoked', scope);
      expect(ctl.monitoring, isFalse);
      expect(ctl.granted, isFalse);
      expect(backend.entries.last['paused'], true);
      expect(backend.policy['read'], false);
      expect(backend.policy['proactive'], false);
      native.calls.clear();
      await event('tick', scope);
      expect(native.calls, isEmpty);
    },
  );

  test(
    'stop during an in-flight background sample discards data and does not restart',
    () async {
      native.supportsMonitor = true;
      await ctl.refresh(inspect: true);
      await ctl.enableAll(ctl.scope!);
      await ctl.refresh(inspect: true);
      foreground = false;
      backend.entries.clear();
      native.gate = Completer<void>();
      native.entered = Completer<void>();
      final sampling = event('tick', ctl.scope);
      await native.entered!.future.timeout(const Duration(seconds: 2));
      native.running = false;
      await event('stopped', ctl.scope);
      native.gate!.complete();
      await sampling;
      foreground = true;
      await ctl.refresh(inspect: true);
      expect(backend.entries.first['paused'], true);
      expect(ctl.monitoring, false);
      expect(native.calls.where((v) => v == 'startMonitoring'), hasLength(1));
    },
  );

  test(
    'no visible notification or changed identity cannot silently start monitoring',
    () async {
      native.supportsMonitor = true;
      native.notices = false;
      await ctl.refresh(inspect: true);
      await ctl.enableAll(ctl.scope!);
      await ctl.refresh(inspect: true);
      expect(ctl.monitoring, false);
      expect(native.calls, isNot(contains('startMonitoring')));
      final previous = ctl.scope!;
      native.notices = true;
      char = 'bob';
      ctl.checkIdentity();
      await ctl.refresh(inspect: true);
      await ctl.startMonitor(previous);
      expect(ctl.monitoring, false);
      expect(native.calls, isNot(contains('startMonitoring')));
    },
  );

  test('disabled does no HTTP, no sample and no settings launch', () async {
    backend.policy = const PhoneUsagePolicy(read: true).json;
    await ctl.refresh();
    expect(backend.calls, isEmpty);
    await ctl.refresh(inspect: true);
    expect(native.calls, isNot(contains('sample')));
    expect(native.calls, isNot(contains('openSettings')));
    expect(ctl.settings.policy.read, isFalse);
  });
  test('explicitly local statistics are previewed but never posted', () async {
    await allow({'statistics': true, 'review': true});
    expect(ctl.preview['week']['covered_days'], 2);
    expect(ctl.preview['month']['top'], isEmpty);
    expect(backend.entries, isEmpty);
    expect(jsonEncode(native.state), isNot(contains('NEVER_SEND')));
  });
  test(
    'totals, aliases, history and proactive are independent grants',
    () async {
      await allow({'read': true, 'statistics': true});
      var post = backend.entries.last;
      expect(post, isNot(contains('month')));
      expect(post['recent'], isNot(contains('category')));
      expect(post['recent'], isNot(contains('alias')));
      await ctl.change(ctl.scope, {
        'level': 'alias',
        'aliases': {'local-only': 'Reader'},
        'history': true,
      });
      await ctl.refresh(inspect: true);
      post = backend.entries.last;
      expect(post['month']['top'][0]['alias'], 'Reader');
      expect(post['recent']['alias'], 'Reader');
      expect(post['recent'], isNot(contains('previous_alias')));
      expect(jsonEncode(post), isNot(contains('NEVER_SEND')));
      expect(jsonEncode(post), isNot(contains('local-only')));
      await ctl.change(ctl.scope, {'read': false, 'proactive': true});
      await ctl.refresh(inspect: true);
      post = backend.entries.last;
      expect(post, isNot(contains('week')));
      expect(post['recent']['category'], 'reading');
      expect(post['recent'], isNot(contains('alias')));
      final count = backend.entries.length;
      await ctl.change(ctl.scope, {'muted': true});
      await ctl.refresh(inspect: true);
      expect(backend.entries.length, count);
    },
  );
  test(
    'a denied lease cannot resume on reconnect without explicit opt-in',
    () async {
      await allow();
      backend.entries.clear();
      backend.fail = 403;
      await ctl.refresh(inspect: true);
      expect(ctl.settings.policy.read, isFalse);
      backend.fail = null;
      await ctl.refresh();
      expect(backend.policy['read'], isFalse);
      expect(backend.entries, isEmpty);
    },
  );
  test('local-only review remains available with an offline server', () async {
    backend.fail = 503;
    await allow({'statistics': true});
    expect(ctl.preview['week']['covered_days'], 2);
    expect(backend.entries, isEmpty);
  });
  test('clear while offline survives restart and revokes first', () async {
    await allow();
    backend.fail = 503;
    final scope = ctl.scope!;
    await ctl.change(scope, {}, clear: true);
    expect(native.prefs[scope], isNull);
    expect(jsonDecode(native.state[scope]!)['pending'], isTrue);
    expect(ctl.issue, UsageIssue.pending);
    ctl.dispose();
    backend.fail = null;
    backend.calls.clear();
    backend.entries.clear();
    ctl = create();
    await ctl.refresh();
    expect(backend.calls, ['GET', 'PATCH']);
    expect(backend.policy, const PhoneUsagePolicy().json);
    expect(backend.entries, isEmpty);
    expect(jsonDecode(native.state[scope]!)['pending'], isFalse);
  });
  test(
    'pause cancels in-flight sample; paused upload precedes resume',
    () async {
      await allow();
      backend.entries.clear();
      native.gate = Completer();
      native.entered = Completer();
      final task = ctl.refresh();
      await native.entered!.future;
      foreground = false;
      ctl.pause();
      backend.fail = 503;
      native.gate!.complete();
      await task;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(backend.entries, isEmpty);
      backend.fail = null;
      foreground = true;
      await ctl.refresh(inspect: true);
      expect(backend.entries.first['paused'], true);
      expect(backend.entries.last, contains('recent'));
      expect(
        backend.entries.last['sequence'],
        greaterThan(backend.entries.first['sequence']),
      );
    },
  );
  test(
    'switching characters during native sampling cannot publish across scopes',
    () async {
      await allow();
      final scope = ctl.scope;
      backend.entries.clear();
      native.entered = Completer();
      native.gate = Completer();
      final pending = ctl.refresh();
      await native.entered!.future;
      char = 'bob';
      ctl.checkIdentity();
      native.gate!.complete();
      await pending;
      await ctl.refresh(inspect: true);
      expect(backend.entries, isEmpty);
      expect(ctl.scope, isNot(scope));
      expect(ctl.settings.enabled, isFalse);
      await ctl.change(scope, {'enabled': true});
      expect(ctl.settings.enabled, isFalse);
    },
  );
  test(
    'revoked system usage access stops collection and cancels sharing',
    () async {
      await allow();
      backend.entries.clear();
      native.calls.clear();
      native.granted = false;
      await ctl.refresh();
      expect(native.calls, isNot(contains('sample')));
      expect(backend.entries, isEmpty);
      expect(backend.policy['read'], false);
      expect(ctl.hasConsent, false);
    },
  );
  test('server permission change is never silently overwritten', () async {
    await allow();
    backend.entries.clear();
    backend.revision++;
    backend.policy = const PhoneUsagePolicy().json;
    await ctl.refresh(inspect: true);
    expect(ctl.settings.policy.read, isFalse);
    expect(backend.entries, isEmpty);
  });
  test('old server, mismatched session and denied HTTP fail closed', () async {
    backend.fail = 404;
    await ctl.refresh(inspect: true);
    expect(ctl.issue, UsageIssue.upgrade);
    backend.fail = 403;
    await ctl.refresh(inspect: true);
    expect(ctl.available, false);
    backend.fail = null;
    backend.wrong = 'bob';
    await ctl.refresh(inspect: true);
    expect(ctl.available, false);
    expect(backend.entries, isEmpty);
  });

  test(
    'real loopback HTTP transport sends the scoped, versioned API and sensor time',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <UsageMap>[];
      server.listen((r) async {
        final body = await utf8.decoder.bind(r).join();
        requests.add({
          'method': r.method,
          'path': r.uri.path,
          'session': r.headers.value(presenceSessionHeader),
          'auth': r.headers.value('authorization'),
          'data': body.isEmpty ? null : jsonDecode(body),
        });
        r.response.headers.contentType = ContentType.json;
        r.response.write(
          jsonEncode(
            r.uri.path == '/v1/sessions'
                ? {
                    'session_id': 'sid-a',
                    'owner_id': 'owner',
                    'char_id': 'alice',
                    'domain': 'reality',
                  }
                : {
                    'version': 1,
                    'char_id': 'alice',
                    'revision': 42,
                    'policy': const PhoneUsagePolicy().json,
                    'status': 'paused',
                  },
          ),
        );
        await r.response.close();
      });
      final client = BackendClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        settingsStore: _Trusted(),
        httpClientFactory: _Http().open,
      );
      try {
        final b = PhoneUsageBinding(client, 'fixture', 'owner', 'alice');
        await b.remote(() => true);
        await b.commit(() => true, 42, const PhoneUsagePolicy());
        await b.post(() => true, {'paused': true});
        await client.pushSensorData(
          token: 'fixture',
          observedAt: 1700000000,
          battery: 28,
        );
        expect(requests.map((e) => e['method']), [
          'POST',
          'GET',
          'PATCH',
          'POST',
          'POST',
        ]);
        for (final r in requests.skip(1).take(3)) {
          expect(r['path'], '/sensor/phone-usage');
          expect(r['session'], 'sid-a');
          expect(r['auth'], 'Bearer fixture');
        }
        expect(requests.last['data'], {
          'battery': 28,
          'observed_at': 1700000000,
        });
      } finally {
        client.transportSharedClient?.close(force: true);
        await server.close(force: true);
      }
    },
  );

  Widget page({bool readOnly = false, bool dark = false}) => MaterialApp(
    theme: dark ? ThemeData.dark() : ThemeData.light(),
    locale: Locale(dark ? 'zh' : 'en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SingleChildScrollView(
        child: AmbientPermissions(
          c: dark ? YxPalette.dark : YxPalette.light,
          phoneUsage: ctl,
          character: () => 'Alice',
          readOnly: readOnly,
          onChanged: (_, _) async {},
        ),
      ),
    ),
  );
  Future<void> showSheet(WidgetTester tester, {bool readOnly = false}) async {
    Future<void> noop() async {}
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CapabilitySheet(
            c: YxPalette.light,
            controlsOnly: !readOnly,
            phoneUsage: ctl,
            usageCharacter: () => 'Casey',
            onAmbientChanged: (_, _) async {},
            onLoadStatus: () async => CapabilityStatus(
              notificationsEnabled: true,
              overlayEnabled: true,
              accessibilityEnabled: false,
              deviceAdminEnabled: false,
              activityRecognitionEnabled: false,
              backgroundNotificationsEnabled: readOnly,
              backgroundServiceRunning: readOnly,
              backgroundPollStatus: const BackgroundPollStatus(
                transport: 'foregroundPoll',
              ),
              relayConnectionStatus: const RelayConnectionStatus(),
              notificationGateStatus: const NotificationGateStatus(),
              overlayErrorStatus: const OverlayErrorStatus(),
              ignoringBatteryOptimizations: false,
              screenContextUploadEnabled: false,
              backendBaseUrl: 'https://example.invalid',
              backendReachable: true,
              backendBusy: false,
              backendError: null,
            ),
            onRequestNotifications: noop,
            onRequestIgnoreBatteryOptimizations: noop,
            onRequestOverlay: noop,
            onRequestAccessibility: noop,
            onRequestDeviceAdmin: noop,
            onRequestActivityRecognition: noop,
            onToggleScreenContextUpload: (_) async {},
            onTestBackend: noop,
            onFetchDiagnostics: () async => throw UnimplementedError(),
            historyLoaded: false,
            loadingHistory: false,
            historyError: null,
            gardenLoaded: false,
            loadingGarden: false,
            gardenError: null,
            mobileActive: true,
            pollingMobile: false,
            mobileError: null,
            mobileReceivedCount: 0,
            lastMobileContent: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'capabilities show bar preference, service and route without switches',
    (tester) async {
      await showSheet(tester, readOnly: true);
      expect(find.text('Notification bar preference'), findsOneWidget);
      expect(find.text('Delivery mode'), findsOneWidget);
      expect(find.text('In app · periodic background checks'), findsOneWidget);
      expect(find.textContaining('Service running'), findsWidgets);
      expect(find.byType(Switch), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'permissions sheet reaches phone usage; returning from Android settings does not grant sharing',
    (tester) async {
      native.granted = false;
      await showSheet(tester);
      expect(find.text('Developer diagnostics'), findsNothing);
      expect(find.textContaining('Notification gate test mode'), findsNothing);
      expect(find.text('Share visible screen text'), findsOneWidget);
      for (final target in [
        find.byTooltip('Phone usage'),
        find.text('Allow usage access in system settings'),
      ]) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      expect(native.calls, contains('openSettings'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      native.granted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        ctl.granted,
        isTrue,
        reason: '${native.calls} ${ctl.device} ${ctl.issue}',
      );
      expect(backend.entries, isEmpty);
      expect(native.calls, isNot(contains('configure')));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('observation page never modifies settings', (tester) async {
    await tester.pumpWidget(page(readOnly: true));
    await tester.pumpAndSettle();
    expect(find.text('Phone usage'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    expect(native.calls, isNot(contains('configure')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'notification approval completes the requested session, not an unrelated permission',
    (tester) async {
      native.supportsMonitor = true;
      native.notices = false;
      final asked = <String>[];
      messenger.setMockMethodCallHandler(PlatformSettingsChannel.channel, (
        call,
      ) async {
        if (call.method.startsWith('request')) asked.add(call.method);
        if (call.method == 'getAmbientSettings') {
          return {'usageGranted': true, 'usageSupported': true};
        }
        return null;
      });
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      for (final target in [
        find.byTooltip('Phone usage'),
        find.byKey(const ValueKey('usage-all')),
        find.text('Enable all'),
      ]) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      expect(asked, ['requestNotificationPermission']);
      expect(ctl.monitoring, isFalse);
      native.notices = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(ctl.monitoring, isTrue);
      expect(native.calls.where((m) => m == 'startMonitoring'), hasLength(1));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'all is explicit, one flow, cancel is inert and turn-off revokes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      native.supportsMonitor = true;
      native.granted = false;
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Phone usage'));
      final all = find.byKey(const ValueKey('usage-all'));
      expect(tester.widget<Switch>(all).value, isFalse);
      await tap(all);
      await tap(find.text('Cancel'));
      expect(native.calls, isNot(contains('openSettings')));
      await tap(all);
      await tap(find.text('Enable all'));
      expect(native.calls, contains('openSettings'));
      expect(native.calls, isNot(contains('configure')));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      native.granted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(all).value, isTrue);
      expect(ctl.monitoring, isTrue);
      expect(
        backend.policy,
        const PhoneUsagePolicy(
          read: true,
          history: true,
          proactive: true,
          level: 'category',
        ).json,
      );
      expect(find.byType(ChoiceChip), findsNothing);
      expect(native.calls, isNot(contains('apps')));
      await tap(all);
      expect(ctl.settings.enabled, isFalse);
      expect(ctl.monitoring, isFalse);
      expect(native.running, isFalse);
      expect(backend.policy, const PhoneUsagePolicy().json);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'mobile settings narrow ${dark ? "zh dark" : "en light"} opt-in, share and clear',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 760));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(page(dark: dark));
        await tester.pumpAndSettle();
        await tap(find.byTooltip(dark ? '手机使用' : 'Phone usage'));
        expect(ctl.granted, isTrue);
        await tap(find.byKey(const ValueKey('usage-custom')));
        expect(find.byKey(const ValueKey('usage-enabled')), findsOneWidget);
        await tap(find.byKey(const ValueKey('usage-enabled')));
        await tap(find.byKey(const ValueKey('usage-statistics')));
        expect(find.textContaining('Alice'), findsOneWidget);
        await tap(find.byKey(const ValueKey('usage-read')));
        await tap(find.byKey(const ValueKey('usage-history')));
        expect(backend.entries.last, contains('month'));
        final clear = dark ? '清除本机统计并停用' : 'Clear local totals and turn off';
        await tap(find.text(clear));
        await tap(find.widgetWithText(TextButton, clear).last);
        expect(ctl.settings.enabled, false);
        expect(backend.policy['read'], false);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
