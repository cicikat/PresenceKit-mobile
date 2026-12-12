import 'package:flutter/material.dart';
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
    calls.clear();
    PlatformSettingsChannel.debugForceChannelAvailable = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformSettingsChannel.channel, (
          call,
        ) async {
          calls.add(call.method);
          switch (call.method) {
            case 'getBackgroundNotificationsEnabled':
              if (failRead) throw PlatformException(code: 'read_failed');
              return compatibility;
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
              if (compatibility) fcm = false;
              return null;
            case 'setFcmPushEnabled':
              fcm = (call.arguments as Map)['enabled'] == true;
              return null;
            case 'requestNotificationPermission':
              return null; // Denied: do not falsely turn off the saved choice.
          }
          throw PlatformException(code: 'unexpected_method');
        });
  });

  tearDown(() {
    PlatformSettingsChannel.debugForceChannelAvailable = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformSettingsChannel.channel, null);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: NotificationSettings(
              c: YxPalette.light,
              hasCredential: true,
              characterId: 'char-a',
              onEditRelay: () async {},
              onChanged: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('消息通知').first);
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
    expect(find.textContaining('已显示，可拖'), findsOneWidget);
    expect(bubble, findsNothing);
    expect(find.textContaining('华为手机'), findsOneWidget);
    edgeRunning = false;
    await resume();
    expect(find.textContaining('未运行，请检查通知权限'), findsOneWidget);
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
    await open(tester);
    final bubbleKey = find.byKey(const ValueKey('message-bubble'));
    final quietKey = find.byKey(const ValueKey('message-bubble-quiet'));
    expect(tester.widget<Switch>(bubbleKey).value, isFalse);
    expect(quietKey, findsNothing);
    await tester.ensureVisible(bubbleKey);
    await tester.tap(bubbleKey);
    await tester.pumpAndSettle();
    expect(bubble, isTrue);
    expect(permission, isFalse);
    expect(compatibility, isFalse);
    await tester.ensureVisible(quietKey);
    await tester.tap(quietKey);
    await tester.pumpAndSettle();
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
      expect(toggle(tester).value, isTrue);
      expect(find.textContaining('还需要在系统设置中允许'), findsOneWidget);
      expect(calls, contains('requestNotificationPermission'));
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
      expect(find.text('系统推送'), findsOneWidget);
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
      expect(find.textContaining('还需要在系统设置中允许'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      permission = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(toggle(tester).value, isTrue);
      expect(find.text('后台接收'), findsOneWidget);
    },
  );
}
