import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/diary_controller.dart';
import 'package:presencekit_mobile/controllers/garden_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/widgets/common_widgets.dart';
import 'package:presencekit_mobile/widgets/conversation_presentation.dart';
import 'package:presencekit_mobile/widgets/diary_widgets.dart';
import 'package:presencekit_mobile/widgets/garden_widgets.dart';
import 'package:presencekit_mobile/widgets/life_section_shell.dart';
import 'package:presencekit_mobile/widgets/reference_layout_shell.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('ReferenceSong')
      ..addFont(rootBundle.load('assets/fonts/NotoSerifCJKsc-Regular.otf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    AppTypography.family = 'ReferenceSong';
  });
  tearDownAll(() => AppTypography.family = null);

  for (final layout in DailyLayout.values) {
    for (final language in ['zh', 'en']) {
      testWidgets(
        'life children keep navigation and actions at 320px $layout $language',
        (tester) async {
          tester.view.physicalSize = const Size(320, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          const store = AppSettingsStore();
          final backend = BackendClient(
            baseUrl: 'http://127.0.0.1:1',
            settingsStore: store,
          );
          final diary =
              DiaryController(backend: () => backend, token: () => null)
                ..loaded = true
                ..entries.add(
                  const DiaryListItem(
                    date: '2026-12-07',
                    title: 'A quiet afternoon',
                    emotion: null,
                  ),
                );
          final garden =
              GardenController(backend: () => backend, token: () => null)
                ..state = GardenState.fromJson({
                  'slots': [
                    for (var i = 0; i < 8; i++)
                      {'name': 'Flower $i', 'stage_progress': .6},
                  ],
                });
          addTearDown(diary.dispose);
          addTearDown(garden.dispose);
          for (final route in [AppRoute.diary, AppRoute.garden]) {
            final c = dailyLayoutPalette(layout, YxPalette.light);
            await tester.pumpWidget(
              MaterialApp(
                locale: Locale(language),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(1.8)),
                  child: child!,
                ),
                home: Scaffold(
                  body: RepaintBoundary(
                    key: const ValueKey('life-review'),
                    child: ColoredBox(
                      color: c.surface,
                      child: ReferenceLayoutShell(
                        layout: layout,
                        route: route,
                        c: c,
                        name: 'Companion',
                        dark: false,
                        onRoute: (_) {},
                        onMenu: () {},
                        onSettings: () {},
                        onToggleTheme: () {},
                        child: LifeSectionShell(
                          c: c,
                          route: route,
                          onRoute: (_) {},
                          child: route == AppRoute.diary
                              ? DiaryPage(
                                  c: c,
                                  profileDisplayName: 'Companion',
                                  controller: diary,
                                  onBack: () {},
                                )
                              : GardenPage(
                                  c: c,
                                  profileDisplayName: 'Companion',
                                  controller: garden,
                                  onBack: () {},
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(find.byType(LifeNavigationBar), findsOneWidget);
            expect(find.byType(PageHeader), findsNothing);
            expect(tester.takeException(), isNull);
            if (route == AppRoute.garden) {
              final before = tester.getRect(find.byType(LifeNavigationBar));
              final scroll = find.descendant(
                of: find.byType(GardenPage),
                matching: find.byType(Scrollable),
              );
              await tester.drag(scroll.first, const Offset(0, -180));
              await tester.pump();
              expect(tester.getRect(find.byType(LifeNavigationBar)), before);
              expect(tester.takeException(), isNull);
            }
            if (const bool.fromEnvironment('LIFE_REVIEW')) {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const ValueKey('life-review')),
              );
              await tester.runAsync(() async {
                final picture = await boundary.toImage(pixelRatio: 1);
                final bytes = await picture.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                picture.dispose();
                final directory = Directory('build/life-review')
                  ..createSync(recursive: true);
                await File(
                  '${directory.path}/${layout.name}-${route.name}-$language.png',
                ).writeAsBytes(bytes!.buffer.asUint8List());
              });
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
