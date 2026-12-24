import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:presencekit_mobile/main.dart'
    show SettingsPage, AppLanguage, YxPrefs;

import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/l10n/generated/app_localizations.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/services/platform_settings_channel.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/widgets/notification_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var supportedBubble = false;
  var edgeSupported = false;
  var edgePermission = false;
  var edgeEnabled = false;
  var edgeRunning = false;
  var bubble = false;
  var quiet = false;
  var compatibility = false;
  var fcm = false;
  var permission = false;
  var failSave = false;
  var failRead = false;
  var stopped = false;
  var credential = true;
  var signedIn = false;
  final screen = GlobalKey();
  final calls = <String>[];

  setUp(() {
    supportedBubble = false;
    edgeSupported = false;
    edgePermission = false;
    edgeEnabled = false;
    edgeRunning = false;
    bubble = false;
    quiet = false;
    compatibility = false;
    fcm = false;
    permission = false;
    failSave = false;
    failRead = false;
    stopped = false;
    credential = true;
    signedIn = false;
    calls.clear();
    PlatformSettingsChannel.debugForceChannelAvailable = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformSettingsChannel.channel, (
          call,
        ) async {
          calls.add(call.method);
          switch (call.method) {
            case 'getNotificationBarStatus':
              if (failRead) throw PlatformException(code: 'read_failed');
              compatibility |= fcm;
              fcm = false;
              final state = !compatibility
                  ? 'off'
                  : !credential
                  ? 'credential'
                  : !permission
                  ? 'permission'
                  : stopped
                  ? 'stopped'
                  : 'active';
              return {
                'selected': compatibility,
                'state': state,
                'active': state == 'active',
              };
            case 'getMessageEdgeStatus':
              return {
                'supported': edgeSupported,
                'permission': edgePermission,
                'enabled': edgeEnabled,
                'running': edgeRunning,
                'huawei': true,
              };
            case 'setMessageEdge':
              final value = (call.arguments as Map)['enabled'] == true;
              if (value && !edgePermission) return false;
              edgeEnabled = value;
              edgeRunning = value;
              return true;
            case 'getMessageBubbleStatus':
              return {
                'supported': supportedBubble,
                'enabled': bubble,
                'quiet': quiet,
              };
            case 'setMessageBubble':
              bubble = (call.arguments as Map)['enabled'] == true;
              quiet = (call.arguments as Map)['quiet'] == true;
              return null;
            case 'openMessageBubbleSettings':
              return null;
            case 'areNotificationsEnabled':
              return permission;
            case 'getFcmPushStatus':
              return {
                'enabled': fcm,
                'state': fcm ? 'registered' : 'unconfigured',
              };
            case 'setBackgroundNotificationsEnabled':
              if (failSave) throw PlatformException(code: 'save_failed');
              compatibility = (call.arguments as Map)['value'] == true;
              if (compatibility) {
                stopped = false;
              } else {
                edgeEnabled = bubble = quiet = false;
              }
              return null;
          }
          throw PlatformException(code: 'unexpected_method');
        });
  });

  tearDown(() {
    PlatformSettingsChannel.debugForceChannelAvailable = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformSettingsChannel.channel, null);
  });

  Future<void> open(
    WidgetTester tester, {
    bool page = false,
    bool dark = false,
  }) async {
    final controls = NotificationSettings(
      c: YxPalette.light,
      onSignIn: () async {
        signedIn = true;
      },
      onChanged: () async {},
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: screen,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'PKScreenshot'),
          locale: const Locale('zh'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: page
              ? SettingsPage(
                  c: dark ? YxPalette.dark : YxPalette.light,
                  language: AppLanguage.system,
                  hasAdminToken: true,
                  backendBaseUrl: 'http://127.0.0.1:8080',
                  ownerUserId: '10001',
                  dark: dark,
                  modelRouting: dark ? const Text('routing probe') : null,
                  activeThemePresetName: null,
                  themePresetCount: 0,
                  prefs: const YxPrefs(),
                  profileDisplayName: 'Nova',
                  profileAvatarBytes: null,

                  dreamSettings: dark
                      ? const DreamSettings(
                          enableDreamLorebook: true,
                          worldLayer: 'world',
                          jailbreakPreset: 'preset',
                        )
                      : null,
                  settingsBusy: false,
                  settingsError: null,

                  stickerEnabled: false,
                  autoPlayVoice: false,
                  onTheme: (_) {},
                  onLanguage: (_) {},
                  onManageThemes: () {},
                  onPrefs: (_) {},
                  onEditProfileName: () {},
                  onImportProfileAvatar: () {},
                  onResetProfileAvatar: () {},
                  onStickerEnabledChanged: (_) {},
                  onAutoPlayVoiceChanged: (_) {},

                  onDreamLorebook: (_) {},
                  onDreamWorldLayer: (_) {},
                  onDreamJailbreak: (_) {},
                  onEditCredential: () {},
                  onOpenCapabilities: () {},
                  onEditBackend: () {},
                  notificationControls: controls,
                )
              : Scaffold(body: SingleChildScrollView(child: controls)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Switch toggle(WidgetTester tester) => tester.widget<Switch>(
    find.byKey(const ValueKey('message-notifications')),
  );

  testWidgets('edge ball permission, recovery and opt-out on a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    supportedBubble = true;
    edgeSupported = true;
    compatibility = true;
    permission = true;
    await open(tester);
    final edge = find.byKey(const ValueKey('message-edge'));
    final bubble = find.byKey(const ValueKey('message-bubble'));
    final retry = find.byKey(const ValueKey('message-edge-restart'));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> resume() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    expect(tester.widget<Switch>(edge).value, isFalse);
    expect(calls, isNot(contains('setMessageEdge')));
    await tap(edge);
    expect(edgeEnabled, isFalse);
    expect(find.textContaining('允许显示悬浮窗'), findsOneWidget);
    edgePermission = true;
    await resume();
    await tap(edge);
    expect(tester.widget<Switch>(edge).value, isTrue);
    expect(find.text('已显示'), findsOneWidget);
    expect(bubble, findsNothing);
    expect(find.textContaining('华为手机'), findsNothing);
    edgeRunning = false;
    await resume();
    expect(find.textContaining('未运行，点开关重试'), findsOneWidget);
    await tap(retry);
    expect(edgeRunning, isTrue);
    await tap(edge);
    expect(edgeEnabled, isFalse);
    expect(edgeRunning, isFalse);
    expect(bubble, findsOneWidget);
    expect(
      calls.where((e) => e.contains('Usage') || e.contains('Accessibility')),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  test('native preference errors reach the settings store caller', () async {
    failSave = true;
    await expectLater(
      const AppSettingsStore().saveBackgroundNotificationsEnabled(true),
      throwsA(isA<PlatformException>()),
    );
  });

  testWidgets('bubble opt-in and quiet setting use notification channel only', (
    tester,
  ) async {
    supportedBubble = true;
    permission = true;
    compatibility = true;
    await open(tester);
    final bubbleKey = find.byKey(const ValueKey('message-bubble'));
    final quietKey = find.byKey(const ValueKey('message-bubble-quiet'));
    expect(tester.widget<Switch>(bubbleKey).value, isFalse);
    expect(quietKey, findsNothing);
    await tester.ensureVisible(bubbleKey);
    await tester.tap(bubbleKey);
    await tester.pumpAndSettle();
    expect(bubble, isTrue);
    expect(permission, isTrue);
    expect(compatibility, isTrue);
    expect(quietKey, findsNothing);
    expect(quiet, isTrue);
    final settings = find.widgetWithText(TextButton, '安卓通知设置');
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    expect(calls, contains('openMessageBubbleSettings'));
    expect(calls.any((method) => method.contains('Overlay')), isFalse);
    await tester.ensureVisible(bubbleKey);
    await tester.tap(bubbleKey);
    await tester.pumpAndSettle();
    expect(bubble, isFalse);
    expect(quietKey, findsNothing);
  });

  testWidgets(
    'permission refusal keeps selection and needs no overlay or relay',
    (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('message-notifications')));
      await tester.pumpAndSettle();
      expect(compatibility, isTrue);
      expect(toggle(tester).value, isFalse);
      expect(find.textContaining('请在系统设置中允许通知'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cancel-bar-intent')));
      await tester.pumpAndSettle();
      expect(compatibility, isFalse);
      expect(calls.any((call) => call.contains('Overlay')), isFalse);
    },
  );

  testWidgets(
    'FCM selection is on even with compatibility off and can be disabled',
    (tester) async {
      fcm = true;
      permission = true;
      await open(tester);
      expect(toggle(tester).value, isTrue);
      expect(find.text('系统推送'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('message-notifications')));
      await tester.pumpAndSettle();
      expect(fcm, isFalse);
      expect(compatibility, isFalse);
      expect(toggle(tester).value, isFalse);
    },
  );

  testWidgets('failed save shows an error and retains confirmed preference', (
    tester,
  ) async {
    await open(tester);
    failSave = true;
    await tester.tap(find.byKey(const ValueKey('message-notifications')));
    await tester.pumpAndSettle();
    expect(toggle(tester).value, isFalse);
    expect(find.text('未能读取或保存通知设置，请重试。'), findsOneWidget);
    expect(calls, isNot(contains('requestNotificationPermission')));
  });

  testWidgets('failed read is unknown and cannot overwrite the saved choice', (
    tester,
  ) async {
    compatibility = true;
    failRead = true;
    permission = true;
    await open(tester);
    expect(toggle(tester).onChanged, isNull);
    expect(find.text('暂时无法读取通知设置，请重试。'), findsOneWidget);
    failRead = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(toggle(tester).value, isTrue);
  });

  testWidgets(
    'return from Android settings refreshes permission and retains selection',
    (tester) async {
      compatibility = true;
      await open(tester);
      expect(find.textContaining('请在系统设置中允许通知'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      permission = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(toggle(tester).value, isTrue);
      expect(find.text('后台接收'), findsNothing);
    },
  );

  testWidgets('interrupted service is not active; one switch retries', (
    tester,
  ) async {
    permission = compatibility = stopped = true;
    await open(tester);
    expect(toggle(tester).value, isFalse);
    expect(find.textContaining('点开关重试'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('message-notifications')));
    await tester.pumpAndSettle();
    expect(toggle(tester).value, isTrue);
    failSave = true;
    await tester.tap(find.byKey(const ValueKey('message-notifications')));
    await tester.pumpAndSettle();
    expect(toggle(tester).value, isTrue);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('missing credentials open login and never claim enabled', (
    tester,
  ) async {
    compatibility = true;
    credential = false;
    await open(tester);
    expect(toggle(tester).value, isFalse);
    await tester.tap(find.byKey(const ValueKey('message-notifications')));
    await tester.pumpAndSettle();
    expect(signedIn, isTrue);
    expect(calls, isNot(contains('setBackgroundNotificationsEnabled')));
  });

  testWidgets(
    'dark routing and dream choices have white text on dark surfaces',
    (tester) async {
      await open(tester, page: true, dark: true);
      final module = find.text('梦境设置');
      await tester.ensureVisible(module);
      await tester.tap(module);
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButton<String>), findsNWidgets(4));
      for (final finder in [
        find.text('routing probe'),
        find.byType(DropdownButton<String>).first,
        find.byType(FilterChip).first,
      ]) {
        final scheme = Theme.of(tester.element(finder)).colorScheme;
        expect(scheme.onSurface, Colors.white);
        expect(scheme.surface.computeLuminance(), lessThan(.2));
      }
    },
  );

  testWidgets('320px bar has one master, optional controls only while active', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const snapshot = bool.fromEnvironment('PK_BAR_SCREENSHOT');
    if (snapshot) {
      await tester.runAsync(() async {
        for (final family in [
          'serif',
          'monospace',
          'PKScreenshot',
          'ReferenceSong',
          'MaterialIcons',
        ]) {
          final loader = FontLoader(family)
            ..addFont(
              rootBundle.load(
                family == 'MaterialIcons'
                    ? 'fonts/MaterialIcons-Regular.otf'
                    : 'assets/fonts/NotoSerifCJKsc-Regular.otf',
              ),
            );
          await loader.load();
        }
      });
    }
    supportedBubble = edgeSupported = permission = true;
    await open(tester, page: true);
    expect(find.text('通知栏'), findsNothing);
    await tester.ensureVisible(find.text('系统配置'));
    await tester.tap(find.text('系统配置'));
    await tester.pumpAndSettle();
    final switches = find.descendant(
      of: find.byType(NotificationSettings),
      matching: find.byType(Switch),
    );
    expect(find.text('通知栏'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.text('通知栏')),
      alignment: 0.18,
    );
    await tester.pumpAndSettle();
    expect(switches, findsOneWidget);
    final toggle = find.byKey(const ValueKey('message-notifications'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(switches, findsNWidgets(3));
    expect(find.textContaining('可选'), findsNWidgets(2));
    expect(
      find.textContaining(RegExp('兼容接收|高级|ntfy|系统推送|中继|气泡更新')),
      findsNothing,
    );
    expect(
      calls.where((e) => e.contains('Fcm') || e.contains('Relay')),
      isEmpty,
    );
    if (snapshot) {
      final boundary =
          screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'build/pk23-bar.png',
        ).writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(switches, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
