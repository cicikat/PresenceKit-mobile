import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/main.dart';
import 'package:presencekit_mobile/widgets/life_section_shell.dart';

void main() {
  testWidgets('life navigation stays available in every life page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.localesTestValue = const [Locale('zh')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    // Unconfigured fixture: dismiss the initial credential prompt with Back.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('生活'));
    await tester.pumpAndSettle();
    expect(find.text('记忆'), findsOneWidget);
    final header = tester.element(find.byType(LifeNavigationBar));
    await tester.tap(find.text('花园'));
    await tester.pumpAndSettle();
    expect(find.text('记忆'), findsOneWidget);
    for (final label in ['日历', '记录', '日记', '花园', '记忆']) {
      await tester.tap(find.text(label).first);
      // Navigation must remain usable while an unauthenticated child is
      // loading or reporting an error; do not wait for its loading animation.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      for (final tab in ['记忆', '日历', '记录', '日记', '花园']) {
        expect(find.text(tab), findsWidgets);
      }
      expect(
        identical(header, tester.element(find.byType(LifeNavigationBar))),
        isTrue,
      );
      expect(find.byType(PageHeader), findsNothing);
    }
    await tester.tap(find.byKey(const ValueKey('life-tab-lifeRecords')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('life-tab-lifeHub')))
          .getSemanticsData()
          .hasFlag(ui.SemanticsFlag.isSelected),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
