import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/dream_rpg_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/dream_rpg_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/widgets/dream_rpg_view.dart';

class _WidgetRpgBackend extends BackendClient {
  _WidgetRpgBackend()
    : super(
        baseUrl: 'http://127.0.0.1:8080',
        settingsStore: const AppSettingsStore(),
      );

  final turns = <Map<String, dynamic>>[];
  @override
  Future<RpgTurnResult> submitRpgTurn({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    turns.add(Map.of(body));
    if (turns.length == 1) throw const BackendException('timeout');
    return RpgTurnResult(
      dreamId: 'rpg_1',
      roundId: 'r2',
      requestId: body['request_id'],
      status: 'completed',
      sceneRevision: 2,
    );
  }

  @override
  Future<RpgStateSnapshot> loadRpgState({required String token}) async =>
      const RpgStateSnapshot(
        session: RpgSessionState(
          dreamId: 'rpg_1',
          charId: 'c1',
          status: 'active',
          roundStatus: 'idle',
          activeRoundId: 'r1',
          sceneRevision: 1,
          sessionHealth: 'ok',
        ),
      );

  @override
  Future<RpgTranscriptPage> loadRpgTranscript({
    required String token,
    required String dreamId,
    String? before,
    int limit = 50,
  }) async => const RpgTranscriptPage(
    items: [
      RpgEntry(
        entryId: 'c1',
        lane: 'character',
        kind: 'character_reply',
        content: '角色可见内容 <C>plain</C>',
        ts: 1,
        correlationId: 'req1',
      ),
      RpgEntry(
        entryId: 'k1',
        lane: 'kp',
        kind: 'resolution',
        content: '主持人私密回答',
        ts: 2,
        correlationId: 'req1',
      ),
      RpgEntry(
        entryId: 's1',
        lane: 'shared',
        kind: 'user_action',
        content: '共同看到的事件',
        ts: 3,
        correlationId: 'req1',
      ),
    ],
    sceneRevision: 1,
    activeBranchId: 'root',
  );
}

void main() {
  testWidgets('narrow screen switches lanes cleanly and preserves drafts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final backend = _WidgetRpgBackend();
    final ctrl = DreamRpgController(backend: () => backend, token: () => 't');
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DreamRpgView(
            c: YxPalette.light,
            controller: ctrl,
            profileDisplayName: '阿屿',
            onOpenDrawer: () {},
            onWake: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('角色可见内容 <C>plain</C>'), findsOneWidget);
    expect(find.text('共同看到的事件'), findsOneWidget);
    expect(find.text('主持人私密回答'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('rpg-composer-input')),
      '角色草稿',
    );
    await tester.tap(find.text('主持人'));
    await tester.pumpAndSettle();

    expect(find.text('主持人私密回答'), findsOneWidget);
    expect(find.text('共同看到的事件'), findsOneWidget);
    expect(find.text('角色可见内容 <C>plain</C>'), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('rpg-composer-input')))
          .controller!
          .text,
      isEmpty,
    );

    await tester.enterText(
      find.byKey(const ValueKey('rpg-composer-input')),
      '主持草稿',
    );
    await tester.tap(find.text('角色').first);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('rpg-composer-input')))
          .controller!
          .text,
      '角色草稿',
    );
    await tester.tap(find.byKey(const ValueKey('rpg-composer-send')));
    await tester.pumpAndSettle();
    expect(ctrl.currentDraft, '角色草稿');
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(backend.turns.length, 2);
    expect(backend.turns.first, backend.turns.last);
    expect(ctrl.currentDraft, isEmpty);
    expect(ctrl.kpDraft, '主持草稿');
    expect(tester.takeException(), isNull);
  });
}
