import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/dream_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/widgets/dream_entrance_panel.dart';
import 'package:presencekit_mobile/widgets/dream_widgets.dart';

class _EntryBackend extends BackendClient {
  _EntryBackend()
    : super(
        baseUrl: 'http://127.0.0.1:8080',
        settingsStore: const AppSettingsStore(),
      );

  DreamCapabilities caps = const DreamCapabilities(
    supportedModes: ['sandbox', 'scenario', 'future_mode'],
    rpgAvailable: false,
  );
  List<DreamScenarioOption> scenarioList = const [
    DreamScenarioOption(id: 'rain_station', title: '雨夜车站'),
  ];
  bool failScenarios = false;
  int enterCalls = 0;
  String? lastMode;
  String? lastScript;
  int? lastGraph;

  @override
  Future<DreamCapabilities> loadDreamCapabilities({
    required String token,
  }) async => caps;

  @override
  Future<List<DreamScenarioOption>> loadDreamScenarios({
    required String token,
  }) async {
    if (failScenarios) throw const BackendException('offline');
    return scenarioList;
  }

  @override
  Future<bool> enterDream({
    required String token,
    String? charId,
    String? dreamMode,
    String? scriptId,
    int? scenarioGraphVersion,
  }) async {
    enterCalls++;
    lastMode = dreamMode;
    lastScript = scriptId;
    lastGraph = scenarioGraphVersion;
    return true;
  }

  @override
  Future<DreamState> loadDreamState({
    required String token,
    String? charId,
  }) async => DreamState.fromJson({
    'status': 'DREAM_ACTIVE',
    'dream_mode': lastMode ?? 'sandbox',
    'dream_id': 'd1',
  });
}

void main() {
  test('capabilities degrade unknown modes and gate rpg properly', () {
    final withoutRpg = DreamCapabilities.fromJson({
      'supported_modes': ['sandbox', 'scenario', 'unknown_future'],
      'rpg': {'available': true, 'contract_version': 'rpg/v1'},
    });
    expect(withoutRpg.supportsMode('sandbox'), isTrue);
    expect(withoutRpg.supportsMode('scenario'), isTrue);
    expect(withoutRpg.supportsMode('rpg'), isFalse);
    expect(withoutRpg.supportsMode('mirror'), isFalse);

    final withRpg = DreamCapabilities.fromJson({
      'supported_modes': ['sandbox', 'scenario', 'rpg'],
      'rpg': {'available': true, 'contract_version': 'rpg/v1'},
    });
    expect(withRpg.supportsMode('rpg'), isTrue);
  });

  test(
    'mirror slot never sends enter request and scenario passes script_id',
    () async {
      final backend = _EntryBackend();
      final ctrl = DreamController(
        backend: () => backend,
        token: () => 't',
        charId: () => 'c1',
      );
      await ctrl.loadCapabilities();
      await ctrl.loadScenarios();
      expect(ctrl.selectedScriptId, isNull);

      ctrl.selectMode('mirror');
      expect(ctrl.canEnterSelectedMode, isFalse);
      await ctrl.enter();
      expect(backend.enterCalls, 0);

      ctrl.selectMode('rpg');
      expect(ctrl.canEnterSelectedMode, isFalse);
      await ctrl.enter();
      expect(backend.enterCalls, 0);

      ctrl.selectMode('scenario');
      expect(ctrl.canEnterSelectedMode, isFalse);
      await ctrl.enter();
      expect(backend.enterCalls, 0);
      ctrl.selectScript('rain_station');
      expect(ctrl.canEnterSelectedMode, isTrue);
      await ctrl.enter();
      expect(backend.enterCalls, 1);
      expect(backend.lastMode, 'scenario');
      expect(backend.lastScript, 'rain_station');

      ctrl.invalidateLocalSession(clearSettings: true);
      expect(ctrl.selectedMode, 'sandbox');
      expect(ctrl.selectedScriptId, isNull);
      expect(ctrl.scenarios, isEmpty);
      ctrl.dispose();
    },
  );

  test(
    'graph stories require explicit selection and only enter in story mode',
    () async {
      final b = _EntryBackend()
        ..scenarioList = const [
          DreamScenarioOption(id: 'house', title: '房子', graphVersion: 1),
          DreamScenarioOption(id: 'house', title: '重名', graphVersion: 1),
        ];
      final c = DreamController(backend: () => b, token: () => 't');
      addTearDown(c.dispose);
      await c.loadScenarios();
      c.selectMode('scenario');
      expect(c.availableStories, hasLength(1));
      c.selectScript('house');
      c.selectMode('rpg');
      expect(c.availableStories, isEmpty);
      expect(c.canEnterSelectedMode, isFalse);
      c.selectMode('scenario');
      c.selectScript('house');
      await c.enter();
      expect(b.lastGraph, 1);
      expect(b.lastScript, 'house');
    },
  );

  test('rpg enters when capability enabled and script chosen', () async {
    final backend = _EntryBackend()
      ..caps = const DreamCapabilities(
        supportedModes: ['sandbox', 'scenario', 'rpg'],
        rpgAvailable: true,
      );
    final ctrl = DreamController(backend: () => backend, token: () => 't');
    await ctrl.loadCapabilities();
    await ctrl.loadScenarios();
    ctrl.selectMode('rpg');
    expect(ctrl.canEnterSelectedMode, isFalse);
    ctrl.selectScript('rain_station');
    expect(ctrl.canEnterSelectedMode, isTrue);
    await ctrl.enter();
    expect(backend.lastMode, 'rpg');
    expect(backend.lastScript, 'rain_station');
    ctrl.dispose();
  });

  testWidgets('four mode tiles fit 360dp width and mirror disables enter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var mode = 'mirror';
    Future<void> render() => tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DreamEntrance(
            c: YxPalette.dark,
            name: '阿屿',
            loading: false,
            entering: false,
            error: null,
            stats: null,
            canEnter: false,
            enterLabel: '入梦',
            onEnter: () {},
            preparation: DreamModePreparation(
              c: YxPalette.dark,
              selectedMode: mode,
              capabilities: const DreamCapabilities(
                supportedModes: ['sandbox', 'scenario', 'rpg'],
                rpgAvailable: true,
              ),
              scenarios: const [
                DreamScenarioOption(id: 'rain_station', title: '雨夜车站'),
              ],
              selectedScriptId: 'rain_station',
              loadingScenarios: false,
              scenariosError: null,
              settings: DreamSettings.fromJson(const {}),
              worlds: const [],
              settingsBusy: false,
              settingsError: null,
              onSelectMode: (value) => mode = value,
              onSelectScript: (_) {},
              onRetryScenarios: () {},
              onUpdatePref: (_, _) {},
              onRetrySettings: () {},
            ),
          ),
        ),
      ),
    );
    await render();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dream-mode-sandbox')), findsOneWidget);
    expect(find.byKey(const ValueKey('dream-mode-scenario')), findsOneWidget);
    expect(find.byKey(const ValueKey('dream-mode-rpg')), findsOneWidget);
    expect(find.byKey(const ValueKey('dream-mode-mirror')), findsOneWidget);
    expect(tester.takeException(), isNull);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('dream-mode-sandbox')));
    await render();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('下次入梦偏好'));
    await tester.tap(find.text('下次入梦偏好'));
    await tester.pumpAndSettle();
    final choices = find.byType(DropdownButton<String>);
    expect(choices, findsNWidgets(4));
    for (final dropdown in tester.widgetList<DropdownButton<String>>(choices)) {
      expect(dropdown.dropdownColor!.computeLuminance(), lessThan(.2));
      for (final item in dropdown.items!) {
        expect((item.child as Text).style!.color, Colors.white);
      }
    }
    expect(tester.takeException(), isNull);
  });
}
