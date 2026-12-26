import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/dream_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'package:presencekit_mobile/widgets/dream_widgets.dart';
import 'dream_regression_test.dart' show DreamBackend;

class BookBackend extends DreamBackend {
  bool wrongScope = false;
  int reads = 0;
  Completer<Map<String, dynamic>>? pending;
  @override
  Future<Map<String, dynamic>> readDreamBook({
    required String token,
    required String charId,
    String? dreamId,
    int offset = 0,
  }) async {
    reads++;
    expect(token, 'offline');
    expect(charId, 'one');
    if (pending != null) return pending!.future;
    return {
      'char_id': wrongScope ? 'two' : charId,
      if (dreamId == null) ...{
        'items': [
          {
            'char_id': 'one',
            'dream_id': 'book-1',
            'dream_mode': 'rpg',
            'summary_title': '海边的信',
            'summary_preview': '有一封信。',
          },
        ],
        'has_more': false,
      } else ...{
        'dream_id': dreamId,
        'messages': [
          {'role': 'assistant', 'content': '潮水退了。'},
          {'lane': 'kp', 'kind': 'resolution', 'content': '<C>旧线索</C>'},
          {'lane': 'shared', 'kind': 'new_kind', 'content': '落日'},
        ],
      },
    };
  }
}

Widget screen(
  DreamController controller,
  DreamLayout layout,
  VoidCallback wake,
) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: DreamPage(
      layout: layout,
      c: YxPalette.light,
      prefs: const YxPrefs(),
      profileDisplayName: '霁明',
      profileAvatarBytes: null,
      controller: controller,
      onOpenDrawer: () {},
      onWake: wake,
    ),
  ),
);

DreamController makeBook(BookBackend b) => DreamController(
  backend: () => b,
  token: () => 'offline',
  charId: () => 'one',
)..state = DreamState.fromJson({'status': 'REALITY_CHAT'});

void main() {
  for (final layout in DreamLayout.values) {
    testWidgets('entry has no wake/composer then opens $layout', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 680);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final b = BookBackend();
      final c = makeBook(b);
      addTearDown(c.dispose);
      var wakes = 0;
      await tester.pumpWidget(screen(c, layout, () => wakes++));
      expect(find.text('醒来'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('梦册'), findsOneWidget);
      await tester.tap(find.text('自由入梦'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(b.enters, 1);
      expect(wakes, 0);
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), '还没寄出的信');
      c.state = DreamState.fromJson({'status': 'DREAM_CLOSING'});
      await tester.pumpWidget(screen(c, layout, () => wakes++));
      expect(find.byType(TextField), findsNothing);
      expect(find.text('自由入梦'), findsNothing);
      expect(find.text('重试'), findsOneWidget);
      await c.enter();
      expect(b.enters, 1);
      await tester.tap(find.text('重试'));
      expect(wakes, 1);
      c.state = DreamState.fromJson({'status': 'DREAM_ACTIVE'});
      await tester.pumpWidget(screen(c, layout, () => wakes++));
      expect(find.text('还没寄出的信'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
    'book is read-only and the role scope cannot outlive its generation',
    (tester) async {
      final b = BookBackend();
      final c = makeBook(b);
      addTearDown(c.dispose);
      await tester.pumpWidget(screen(c, DreamLayout.classic, () {}));
      await tester.tap(find.text('梦册'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('海边的信'));
      await tester.pumpAndSettle();
      expect(find.text('潮水退了。'), findsOneWidget);
      expect(find.text('<C>旧线索</C>'), findsOneWidget);
      expect(find.text('主持人'), findsOneWidget);
      expect(find.text('共同'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(b.reads, 2);
      expect(b.enters + b.exits + b.wakes, 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('有一封信。'), findsOneWidget);
      c.invalidateLocalSession(clearSettings: true);
      await tester.pump();
      expect(find.text('海边的信'), findsNothing);
    },
  );
  test('book rejects stale results and foreign character', () async {
    final b = BookBackend()..wrongScope = true;
    final c = makeBook(b);
    addTearDown(c.dispose);
    await expectLater(c.readBook(), throwsStateError);
    b.pending = Completer<Map<String, dynamic>>();
    final stale = c.readBook();
    c.invalidateLocalSession(clearSettings: true);
    b.pending!.complete({'char_id': 'one', 'items': []});
    await expectLater(stale, throwsStateError);
  });
  testWidgets('only explicit answers resolve the wake prompt', (tester) async {
    bool? stayed;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                stayed = await showDialog<bool>(
                  context: context,
                  builder: (_) => DreamLeaveDialog(
                    c: YxPalette.light,
                    retentionText: '等一下，车还没来。',
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('等一下，车还没来。'), findsOneWidget);
    await tester.tap(find.text('再待一会儿'));
    await tester.pumpAndSettle();
    expect(stayed, isTrue);
  });
}
