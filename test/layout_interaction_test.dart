import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'package:presencekit_mobile/controllers/voice_input_controller.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/widgets/chat_scene.dart';
import 'package:presencekit_mobile/widgets/conversation_presentation.dart';
import 'package:presencekit_mobile/controllers/dream_controller.dart';
import 'package:presencekit_mobile/widgets/dream_scene.dart';
import 'package:presencekit_mobile/widgets/moonlit_scene.dart';
import 'package:presencekit_mobile/widgets/wujian_bottom_nav.dart';

void main() {
  testWidgets('dream layout changes keep the active session and draft', (
    tester,
  ) async {
    const store = AppSettingsStore();
    final backend = BackendClient(
      baseUrl: 'http://127.0.0.1:8080',
      settingsStore: store,
    );
    final controller = DreamController(
      backend: () => backend,
      token: () => null,
    )..state = DreamState.fromJson({'status': 'DREAM_ACTIVE'});
    var wakes = 0;
    Widget page(DreamLayout layout) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: DreamPage(
          layout: layout,
          c: moonlitPalette(YxPalette.dark),
          prefs: const YxPrefs(),
          profileDisplayName: 'Nova',
          profileAvatarBytes: null,
          controller: controller,
          onOpenDrawer: () {},
          onWake: () {
            wakes++;
          },
        ),
      ),
    );
    await tester.pumpWidget(page(DreamLayout.classic));
    await tester.enterText(find.byType(TextField), 'dream draft');
    await tester.pumpWidget(page(DreamLayout.moonlit));
    expect(find.text('dream draft'), findsOneWidget);
    expect(controller.state!.isActive, isTrue);
    expect(controller.entering, isFalse);
    expect(controller.transitioning, isFalse);
    expect(wakes, 0);
    await tester.tap(find.text('Wake up'));
    expect(wakes, 1);
    await tester.pumpWidget(page(DreamLayout.classic));
    expect(find.text('dream draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  testWidgets('layout changes preserve a focused draft and real navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const store = AppSettingsStore();
    final backend = BackendClient(
      baseUrl: 'http://127.0.0.1:8080',
      settingsStore: store,
    );
    final controller = ChatController(
      backend: () => backend,
      token: () => null,
      settings: const SettingsStore(store),
      relay: const RelayStatusService(store),
    );
    AppRoute? routed;
    Widget page(DailyLayout layout) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Column(children: [Expanded(child: ChatScene(
          c: dailyLayoutPalette(layout, YxPalette.light),
          layout: layout,
          dark: false,
          prefs: const YxPrefs(),
          profileDisplayName: 'Nova',
          profileAvatarBytes: null,
          controller: controller,
          onOpenDrawer: () {},
          onOpenSettings: () {},
          onRoute: (v) {
            routed = v;
          },
          onOpenAttach: () {},
          onToggleTheme: () {},
          onLockNow: () {},
          onOpenOrderAccessibility: () {},
          onOpenMeituan: () {},
          onOpenTaobao: () {},
          onShowOrderBubble: () {},
          onVoiceRecordStart: () async => null,
          onVoiceRecordStop: () async =>
              const VoiceInputResult(text: '', error: null),
          onVoiceRecordCancel: () {},
        )), WujianBottomNav(c: YxPalette.light, route: AppRoute.chat, onRoute: (value) => routed = value)]),
      ),
    );
    await tester.pumpWidget(page(DailyLayout.classic));
    await tester.enterText(find.byType(TextField), 'keep this draft');
    await tester.pumpWidget(page(DailyLayout.letter));
    await tester.pump();
    expect(find.text('keep this draft'), findsOneWidget);
    await tester.tap(find.text('Life'));
    expect(routed, AppRoute.lifeHub);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(page(DailyLayout.classic));
    expect(find.text('keep this draft'), findsOneWidget);
    for (final layout in [DailyLayout.reverie, DailyLayout.noir]) {
      await tester.pumpWidget(page(layout));
      expect(find.text('keep this draft'), findsOneWidget);
      await tester.ensureVisible(find.text('Enter dream'));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -180));
      await tester.pump();
      await tester.tap(find.text('Enter dream'));
      expect(routed, AppRoute.dream);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(page(DailyLayout.messenger));
    expect(find.text('keep this draft'), findsOneWidget);
    expect(find.text("Nova's diary"), findsNothing);
    controller.setReplyTarget(
      ChatMessage(role: 'him', text: 'A quoted message', time: '12:00'),
    );
    await tester.pump();
    expect(find.byType(MessengerReplyPreview), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(MessengerReplyPreview)).dy,
      greaterThan(tester.getBottomLeft(find.byType(TextField)).dy),
    );
    final previewRect = tester.getRect(find.byType(MessengerReplyPreview));
    final inputRect = tester.getRect(
      find.byKey(const ValueKey('messenger-input-surface')),
    );
    expect(previewRect.left, closeTo(inputRect.left, .1));
    expect(previewRect.right, closeTo(inputRect.right, .1));
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pump();
    expect(controller.replyTarget, isNull);
    expect(find.byType(MessengerReplyPreview), findsNothing);
    expect(find.text('keep this draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
