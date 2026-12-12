import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/studio_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/studio_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/widgets/studio/studio_hub_page.dart';
import 'package:presencekit_mobile/widgets/studio/studio_space_detail_page.dart';

/// Spaces belong to the character: the character creates them, the user
/// only views and organises what already exists. The desktop client made
/// the mistake of exposing a user-side create entry (fixed in its PR
/// #44); this test pins the same boundary on mobile so the create path
/// cannot creep back in.
class _StudioBackend extends BackendClient {
  _StudioBackend()
    : super(
        baseUrl: 'http://127.0.0.1:8080',
        settingsStore: const AppSettingsStore(),
      );

  @override
  Future<List<StudioSpace>?> fetchStudioSpaces({
    required String token,
    String? charId,
  }) async => const [StudioSpace(id: 'sp1', title: '共同记账本', subtitle: '他建的空间')];

  @override
  Future<StudioSpace?> fetchStudioSpace({
    required String token,
    required String spaceId,
    String? charId,
  }) async => StudioSpace(
    id: spaceId,
    title: spaceId,
    items:
        (await fetchStudioItems(
          token: token,
          spaceId: spaceId,
          charId: charId,
        )) ??
        [],
  );

  @override
  Future<List<StudioItem>?> fetchStudioItems({
    required String token,
    String? spaceId,
    String? charId,
  }) async => spaceId == null
      ? const [StudioItem(id: 'lib1', title: '文库条目', kind: 'note')]
      : const [StudioItem(id: 'it1', title: '空间里的条目', kind: 'note')];
}

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('space creation is not exposed to the user', () {
    test('studio API has no space-creation call and no POST', () {
      final source = _read('lib/services/api/studio_api.dart');
      expect(source.contains('createStudioSpace'), isFalse);
      expect(source.contains("method: 'POST'"), isFalse);
      expect(source.contains('POST'), isFalse);
    });

    test('controller, hub page and route carry no create callback', () {
      final controller = _read('lib/controllers/studio_controller.dart');
      final hub = _read('lib/widgets/studio/studio_hub_page.dart');
      final route = _read('lib/pages/shell/route_view.dart');
      expect(controller.contains('createSpace'), isFalse);
      expect(hub.contains('onCreateSpace'), isFalse);
      expect(hub.contains('studioNewSpace'), isFalse);
      expect(route.contains('onCreateSpace'), isFalse);
      expect(route.contains('createSpace'), isFalse);
    });

    test('the new-space label is gone from both arb files', () {
      expect(_read('lib/l10n/app_zh.arb').contains('studioNewSpace'), isFalse);
      expect(_read('lib/l10n/app_en.arb').contains('studioNewSpace'), isFalse);
    });
  });

  group('existing-space viewing and organising stays intact', () {
    test('read paths for spaces, items and library remain wired', () {
      final api = _read('lib/services/api/studio_api.dart');
      final controller = _read('lib/controllers/studio_controller.dart');
      expect(api.contains('fetchStudioSpaces'), isTrue);
      expect(api.contains('fetchStudioItems'), isTrue);
      expect(api.contains('/studio/library'), isTrue);
      expect(api.contains('/spaces/'), isTrue);
      expect(controller.contains('loadSpace'), isTrue);
      expect(controller.contains('visibleSpaces'), isTrue);
    });

    testWidgets('hub lists spaces with no create entry and opens detail', (
      tester,
    ) async {
      final backend = _StudioBackend();
      final controller = StudioController(
        backend: () => backend,
        token: () => 'token',
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StudioHubPage(c: YxPalette.light, controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The character's existing space is listed (view/organise entry)…
      expect(find.text('共同记账本'), findsOneWidget);
      // …but there is no user-side create entry anywhere on the hub.
      expect(find.text('新建空间'), findsNothing);
      expect(find.byIcon(Icons.add), findsNothing);

      // Opening the space still drills into its items.
      await tester.tap(find.text('共同记账本'));
      await tester.pumpAndSettle();
      expect(find.byType(StudioSpaceDetailPage), findsOneWidget);
      expect(find.text('空间里的条目'), findsOneWidget);
    });
  });
}
