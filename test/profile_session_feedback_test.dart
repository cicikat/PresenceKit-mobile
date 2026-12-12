import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/widgets/profile_widgets.dart';

void main() {
  final selected = <String>[];
  setUp(selected.clear);

  Future<void> open(WidgetTester tester, {required String name}) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProfileSettingsContent(
              c: YxPalette.dark,
              promptAssets: PromptAssets(
                activeCharacter: 'char-a',
                characters: [
                  PromptAssetOption(id: 'char-a', label: name),
                  const PromptAssetOption(id: 'char-b', label: '第二个角色'),
                ],
              ),
              sessionCharacterId: 'char-a',
              loadingPromptAssets: false,
              savingPromptAssets: false,
              promptAssetsError: null,
              sessionBindError: 'owner_scope_unavailable',
              onSelectCharacter: selected.add,
              onReloadPromptAssets: () {},
              activityCurrent: null,
              moodState: null,
              loadingStatusSnapshot: false,
              statusSnapshotLastSuccessfulAt: null,
              statusSnapshotError: null,
              onReloadStatusSnapshot: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'profile explains a missing owner instead of showing an API code',
    (tester) async {
      await open(tester, name: '小白');
      expect(find.text('owner_scope_unavailable'), findsNothing);
      expect(find.textContaining('管理员'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('role picker remains usable at 320px with a long imported name', (
    tester,
  ) async {
    await open(tester, name: 'Summer bookstore · 夜间图书馆的管理员（长期陪伴 · 第一版）');
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第二个角色').last);
    await tester.pumpAndSettle();
    expect(selected, ['char-b']);
    expect(tester.takeException(), isNull);
  });
}
