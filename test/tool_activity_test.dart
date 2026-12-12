import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/controllers/voice_input_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/tool_activity.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/widgets/chat/wujian_flow.dart';
import 'package:presencekit_mobile/widgets/chat_scene.dart';
import 'package:presencekit_mobile/widgets/conversation_presentation.dart';
import 'package:presencekit_mobile/widgets/tool_activity_widgets.dart';

void main() {
  test(
    'receipt parsing rejects unrelated realms and preserves unknown outcomes',
    () {
      final json = {
        'source': 'reality',
        'event_id': 'e1',
        'chain_id': 'c1',
        'char_id': 'ch',
        'tool_name': 'read_document',
        'status': 'unknown',
      };
      final activity = ToolActivity.tryParse(json)!;
      expect(activity.status, 'unknown');
      expect(
        activity.sameChain(ToolActivity.tryParse({...json, 'event_id': 'e2'})),
        isTrue,
      );
      expect(
        activity.sameChain(
          ToolActivity.tryParse({...json, 'char_id': 'other'}),
        ),
        isFalse,
      );
      expect(ToolActivity.tryParse({...json, 'source': 'dream'}), isNull);
      expect(ToolActivity.tryParse({'tool_name': 'incomplete'}), isNull);
      final entry = ChatLogEntry.fromJson({'tool_activity': json});
      expect(entry.toolActivity!.eventId, 'e1');
      expect(entry.assistant, isEmpty);
      expect(const YxPrefs().showToolActivity, isTrue);
    },
  );

  test('grouped activity exposes turn, request and seq for ordering', () {
    final json = {
      'source': 'reality',
      'event_id': 'e9',
      'chain_id': 'c9',
      'char_id': 'ch',
      'tool_name': 'read_document',
      'status': 'success',
      'turn_id': 'turn_9',
      'request_id': 'req_9',
      'seq': 3,
    };
    final activity = ToolActivity.tryParse(json)!;
    expect(activity.turnId, 'turn_9');
    expect(activity.requestId, 'req_9');
    expect(activity.seq, 3);
    // A standalone activity row carries its correlator only inside the
    // activity payload; the entry must hoist it for turn grouping.
    final entry = ChatLogEntry.fromJson({'tool_activity': json});
    expect(entry.turnId, 'turn_9');
    expect(entry.requestId, 'req_9');
    // Top-level identity wins over the activity payload when both exist.
    final turnEntry = ChatLogEntry.fromJson({
      'turn_id': 'turn_top',
      'request_id': 'req_top',
      'tool_activity': json,
    });
    expect(turnEntry.turnId, 'turn_top');
    expect(turnEntry.requestId, 'req_top');
    // Ungrouped activities stay ungrouped.
    final bare = ChatLogEntry.fromJson({
      'tool_activity': {
        'source': 'reality',
        'event_id': 'e11',
        'chain_id': 'c11',
        'char_id': 'ch',
        'tool_name': 'read_document',
        'status': 'success',
      },
    });
    expect(bare.turnId, isNull);
    expect(bare.toolActivity!.seq, isNull);
  });

  test('activity summary parses from summary, falls back to purpose, '
      'then to the raw tool name', () {
    Map<String, Object> json(Map<String, Object> extra) => {
      'source': 'reality',
      'event_id': 'e1',
      'chain_id': 'c1',
      'char_id': 'ch',
      'tool_name': 'read_document',
      'status': 'success',
      ...extra,
    };
    final withSummary = ToolActivity.tryParse(json({'summary': '整理今晚的安排'}))!;
    expect(withSummary.summary, '整理今晚的安排');
    expect(withSummary.displayLabel, '整理今晚的安排');
    // summary wins over purpose when both are present.
    final both = ToolActivity.tryParse(
      json({'summary': '  汇总句  ', 'purpose': '目的句'}),
    )!;
    expect(both.summary, '汇总句');
    // purpose alone is honoured.
    final purposeOnly = ToolActivity.tryParse(json({'purpose': '目的句'}))!;
    expect(purposeOnly.summary, '目的句');
    expect(purposeOnly.displayLabel, '目的句');
    // Blank or absent summary leaves the raw tool name as the label.
    final blank = ToolActivity.tryParse(json({'summary': '   '}))!;
    expect(blank.summary, isNull);
    expect(blank.displayLabel, 'read_document');
    final absent = ToolActivity.tryParse(json({}))!;
    expect(absent.summary, isNull);
    expect(absent.displayLabel, 'read_document');
  });

  test('sameGroup groups by turn first, then chain, never standalone', () {
    ToolActivity activity({
      required String eventId,
      String? turnId,
      String chainId = '',
      String characterId = 'ch',
    }) => ToolActivity(
      eventId: eventId,
      chainId: chainId,
      characterId: characterId,
      name: 'tool',
      status: 'success',
      turnId: turnId,
    );
    final a = activity(eventId: 'e1', turnId: 't1', chainId: 'c1');
    // Same turn wins even across different chains.
    expect(
      a.sameGroup(activity(eventId: 'e2', turnId: 't1', chainId: 'c2')),
      isTrue,
    );
    // Different turns of one chain stay separate bars.
    expect(
      a.sameGroup(activity(eventId: 'e3', turnId: 't2', chainId: 'c1')),
      isFalse,
    );
    // Without turns, the chain groups.
    final chained = activity(eventId: 'e4', chainId: 'c9');
    expect(chained.sameGroup(activity(eventId: 'e5', chainId: 'c9')), isTrue);
    expect(chained.sameGroup(activity(eventId: 'e6', chainId: 'c8')), isFalse);
    // A different character never groups.
    expect(
      a.sameGroup(activity(eventId: 'e7', turnId: 't1', characterId: 'other')),
      isFalse,
    );
    // Standalone activities (no turn, no chain) never group.
    final solo = activity(eventId: 'e8');
    expect(solo.sameGroup(activity(eventId: 'e9')), isFalse);
    expect(solo.sameGroup(null), isFalse);
  });

  group('WujianActivityBar', () {
    ToolActivity barActivity(
      String eventId,
      String name,
      String status, {
      String? summary,
    }) => ToolActivity(
      eventId: eventId,
      chainId: 'c1',
      characterId: 'ch',
      name: name,
      status: status,
      turnId: 't1',
      summary: summary,
    );

    Future<void> pumpBar(
      WidgetTester tester,
      List<ToolActivity> activities,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: WujianActivityBar(c: YxPalette.light, activities: activities),
          ),
        ),
      );
    }

    testWidgets(
      'collapsed finished group shows a quiet count line, no card chrome',
      (tester) async {
        await pumpBar(tester, [
          barActivity('e1', 'read_schedule', 'success'),
          barActivity('e2', 'build_checklist', 'success'),
        ]);
        expect(find.text('2 tool calls'), findsOneWidget);
        expect(find.text('read_schedule'), findsNothing);
        expect(find.text('build_checklist'), findsNothing);
        final headline = tester.widget<Text>(find.text('2 tool calls'));
        expect(headline.style!.fontSize, 13);
        expect(headline.style!.color, YxPalette.light.ink3);
        // No card face or border anywhere inside the bar.
        expect(
          find.descendant(
            of: find.byType(WujianActivityBar),
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.decoration is BoxDecoration,
            ),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('tap expands per-activity detail and collapses again', (
      tester,
    ) async {
      await pumpBar(tester, [
        barActivity('e1', 'read_schedule', 'success'),
        barActivity('e2', 'build_checklist', 'error'),
      ]);
      await tester.tap(find.byKey(const ValueKey('tool-group-e1')));
      await tester.pump();
      expect(find.text('read_schedule'), findsOneWidget);
      expect(find.text('build_checklist'), findsOneWidget);
      expect(find.text('Call succeeded'), findsOneWidget);
      expect(find.text('Call failed'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tool-group-e1')));
      await tester.pump();
      expect(find.text('read_schedule'), findsNothing);
      expect(find.text('build_checklist'), findsNothing);
    });

    testWidgets('collapsed live group speaks for the running activity', (
      tester,
    ) async {
      await pumpBar(tester, [
        barActivity('e1', 'read_schedule', 'success'),
        barActivity('e2', 'build_checklist', 'running'),
      ]);
      expect(find.text('build_checklist'), findsOneWidget);
      expect(find.text('read_schedule'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('single activity prefers its summary over the tool name', (
      tester,
    ) async {
      await pumpBar(tester, [
        barActivity(
          'e1',
          'build_checklist',
          'success',
          summary: 'Made a little checklist',
        ),
      ]);
      expect(find.text('Made a little checklist'), findsOneWidget);
      expect(find.text('build_checklist'), findsNothing);
    });
  });

  testWidgets(
    'letter scene groups one turn of tool rows into a single quiet bar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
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
      ChatMessage tool(String id, String name, String status, String turn) =>
          ChatMessage(
            role: 'tool',
            text: name,
            time: '22:00',
            turnId: turn,
            toolActivity: ToolActivity(
              eventId: id,
              chainId: 'chain-$turn',
              characterId: 'ch',
              name: name,
              status: status,
              turnId: turn,
            ),
          );
      controller.history.addAll([
        ChatMessage(role: 'him', text: '我先想一下。', time: '22:00'),
        tool('e1', '读取今日安排', 'success', 'turn-a'),
        tool('e2', '生成交互小清单', 'success', 'turn-a'),
        ChatMessage(role: 'him', text: '清单做好了。', time: '22:08'),
        tool('e3', '记下这笔账', 'running', 'turn-b'),
      ]);
      Future<void> openScene(
        DailyLayout layout, {
        bool showTools = true,
      }) async {
        final c = dailyLayoutPalette(layout, YxPalette.light);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              backgroundColor: c.surface,
              body: ChatScene(
                c: c,
                layout: layout,
                dark: false,
                prefs: YxPrefs(showToolActivity: showTools),
                profileDisplayName: '林屿',
                profileAvatarBytes: null,
                userName: '我',
                controller: controller,
                onOpenDrawer: () {},
                onOpenSettings: () {},
                onRoute: (_) {},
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
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      await openScene(DailyLayout.letter);
      // Two turns of activity collapse into exactly two bars: the first
      // turn's pair shows the count summary, the live single speaks its
      // own name, and no per-activity card remains.
      expect(find.byType(WujianActivityBar), findsNWidgets(2));
      expect(find.text('2 项调用'), findsOneWidget);
      expect(find.text('记下这笔账'), findsOneWidget);
      expect(find.text('读取今日安排'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tool-group-e1')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('读取今日安排'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.byKey(const ValueKey('tool-activity-detail-scroll')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await openScene(DailyLayout.classic);
      expect(find.byType(ToolActivityRow), findsNWidgets(3));
      await tester.tap(find.byType(ToolActivityRow).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.byKey(const ValueKey('tool-activity-detail-scroll')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await openScene(DailyLayout.classic, showTools: false);
      expect(find.byType(ToolActivityRow), findsNothing);
      for (final layout in [
        DailyLayout.messenger,
        DailyLayout.reverie,
        DailyLayout.noir,
      ]) {
        await openScene(layout);
        expect(find.byType(ToolActivityRow), findsNothing);
        expect(find.byType(WujianActivityBar), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  testWidgets(
    'long safe activity can be read, scrolled and copied in both views',
    (tester) async {
      tester.view.physicalSize = const Size(320, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final summary = List.generate(
        60,
        (i) => 'A long record line ${i + 1}',
      ).join('\n');
      final activity = ToolActivity.tryParse({
        'source': 'reality',
        'event_id': 'event',
        'char_id': 'character',
        'tool_name': 'safe_tool',
        'status': 'success',
        'summary': summary,
        'arguments': {'token': 'must-not-appear'},
        'result': 'must-not-appear',
        'logs': 'must-not-appear',
      })!;
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      for (final letter in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(letter),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: letter
                    ? WujianActivityBar(
                        c: YxPalette.dark,
                        activities: [activity],
                      )
                    : ToolActivityRow(c: YxPalette.light, activity: activity),
              ),
            ),
          ),
        );
        if (letter) {
          await tester.tap(find.byIcon(Icons.expand_more_rounded));
          await tester.pumpAndSettle();
          expect(
            tester
                .widgetList<Text>(find.text(summary))
                .any((text) => text.maxLines == null),
            isTrue,
          );
          await tester.tapAt(
            tester.getTopLeft(find.text(summary).last) + const Offset(4, 6),
          );
        } else {
          await tester.tap(find.byType(ToolActivityRow));
        }
        await tester.pumpAndSettle();
        final list = find.byKey(const ValueKey('tool-activity-detail-scroll'));
        expect(list, findsOneWidget);
        final scroll = tester.state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        );
        expect(scroll.position.maxScrollExtent, greaterThan(0));
        await tester.drag(list, const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(scroll.position.pixels, greaterThan(0));
        expect(find.textContaining('must-not-appear'), findsNothing);
        await tester.tap(find.byTooltip('Copy'));
        await tester.pumpAndSettle();
        expect(copied, contains('A long record line 60'));
        expect(copied, isNot(contains('must-not-appear')));
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'compact status rows show right-hand dots and joined chains in both themes',
    (tester) async {
      for (final palette in [YxPalette.light, YxPalette.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  for (final status in ['success', 'error', 'unknown'])
                    ToolActivityRow(
                      c: palette,
                      activity: ToolActivity(
                        eventId: status,
                        chainId: 'c',
                        characterId: 'ch',
                        name: status,
                        status: status,
                      ),
                      connectBefore: status != 'success',
                      connectAfter: status != 'unknown',
                    ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.widget<Text>(find.text('success')).style!.fontSize, 9.5);
        final circles = find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).shape == BoxShape.circle,
        );
        expect(circles, findsNWidgets(3));
        expect(
          tester.getCenter(circles.first).dx,
          greaterThan(tester.getTopRight(find.text('success')).dx),
        );
        final colors = tester
            .widgetList<Container>(circles)
            .map((w) => (w.decoration as BoxDecoration).color)
            .toList();
        expect(colors, [
          const Color(0xFF4C9B70),
          const Color(0xFFD36B6B),
          palette.ink3,
        ]);
        expect(tester.getSize(find.byType(ToolActivityRow).first).height, 22);
      }
    },
  );
}
