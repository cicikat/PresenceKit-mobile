import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'package:presencekit_mobile/widgets/reference_layout_shell.dart';

void main() {
  testWidgets(
    'wujian header: emblem opens drawer, contrast toggles theme, clock opens delivery details',
    (tester) async {
      var details = 0;
      var toggled = 0;
      var menuOpened = 0;
      AppRoute? routed;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ReferenceHeader(
              c: YxPalette.light,
              layout: DailyLayout.letter,
              route: AppRoute.chat,
              name: 'Companion',
              userName: '夏',
              connected: true,
              onMenu: () => menuOpened++,
              onSettings: () {},
              onDetails: () => details++,
              dark: false,
              onRoute: (value) => routed = value,
              onToggleTheme: () => toggled++,
            ),
          ),
        ),
      );
      // No old tab row survives.
      expect(find.text('使用情况'), findsNothing);
      expect(find.text('设置'), findsNothing);
      // Personal emblem shows the user's first character and opens the drawer.
      expect(find.text('夏'), findsOneWidget);
      await tester.tap(find.text('夏'));
      expect(menuOpened, 1);
      // Delivery details open without changing tabs.
      await tester.tap(find.byIcon(Icons.schedule_outlined));
      expect(details, 1);
      expect(routed, isNull);
      expect(toggled, 0);
      // The single day/night entry point sits at the far right.
      await tester.tap(find.byIcon(Icons.contrast));
      expect(toggled, 1);
      expect(routed, isNull);
    },
  );
}
