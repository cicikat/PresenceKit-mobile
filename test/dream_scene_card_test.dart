import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/dream_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/widgets/dream_scene_card.dart';

class _SceneBackend extends BackendClient {
  _SceneBackend()
    : super(
        baseUrl: 'http://127.0.0.1:8080',
        settingsStore: const AppSettingsStore(),
      );

  int choiceCalls = 0;
  int paceCalls = 0;
  String? lastChoiceId;
  String? lastPaceMode;
  bool? lastPacePaused;
  int? lastPaceVersion;
  bool expireNextChoice = false;
  int stateLoads = 0;

  @override
  Future<DreamChatResponse> submitDreamChoice({
    required String token,
    required String dreamId,
    required String choiceId,
    required String choiceToken,
    required int turn,
  }) async {
    choiceCalls++;
    lastChoiceId = choiceId;
    if (expireNextChoice) {
      throw const BackendException('dream_choice_expired', statusCode: 409);
    }
    return DreamChatResponse.fromJson({
      'dream_id': dreamId,
      'reply': choiceId == 'go' ? '站台风很大。' : '',
      'saved': choiceId == 'save',
      'scene_card': {
        'version': 1,
        'turn': turn + 1,
        'chapter': '雨夜车站',
        'location': '站台',
        'time': '雨夜',
        'status': [
          {'label': '随身物品', 'value': '蓝色车票'},
        ],
        'choices': [],
      },
    });
  }

  @override
  Future<DreamScenarioPace?> changeDreamPace({
    required String token,
    required String dreamId,
    required String mode,
    required bool paused,
    required int version,
  }) async {
    paceCalls++;
    lastPaceMode = mode;
    lastPacePaused = paused;
    lastPaceVersion = version;
    return DreamScenarioPace(mode: mode, paused: paused, version: version + 1);
  }

  @override
  Future<DreamState> loadDreamState({
    required String token,
    String? charId,
  }) async {
    stateLoads++;
    return DreamState.fromJson({'status': 'DREAM_ACTIVE', 'dream_id': 'd1'});
  }
}

void main() {
  test('fill choice updates composer draft without backend call', () async {
    final backend = _SceneBackend();
    final ctrl = DreamController(backend: () => backend, token: () => 't')
      ..state = DreamState.fromJson({
        'status': 'DREAM_ACTIVE',
        'dream_id': 'd1',
        'scene_card': {
          'version': 1,
          'turn': 1,
          'dream_id': 'd1',
          'token': '123.abc',
          'chapter': '雨夜车站',
          'can_save': true,
          'choices': [
            {
              'id': 'ask',
              'action': 'fill',
              'label': '问一问',
              'text': '下一班车什么时候到？',
            },
            {
              'id': 'go',
              'action': 'send',
              'label': '走向站台',
              'text': '我向站台走去。',
            },
          ],
        },
      });

    await ctrl.submitSceneChoice(ctrl.state!.sceneCard!.choices.first);
    expect(backend.choiceCalls, 0);
    expect(ctrl.composerDraft, '下一班车什么时候到？');
    expect(ctrl.composerDraftRevision, 1);

    await ctrl.saveSceneCheckpoint();
    expect(backend.lastChoiceId, 'save');
    expect(ctrl.sceneNotice, 'saved');

    backend.expireNextChoice = true;
    ctrl.state = DreamState.fromJson({
      'status': 'DREAM_ACTIVE',
      'dream_id': 'd1',
      'scene_card': {
        'version': 1,
        'turn': 2,
        'dream_id': 'd1',
        'token': '123.def',
        'chapter': '雨夜车站',
        'choices': [
          {'id': 'mark', 'action': 'state', 'label': '收好车票', 'text': ''},
        ],
      },
    });
    await ctrl.submitSceneChoice(ctrl.state!.sceneCard!.choices.first);
    expect(ctrl.sceneNotice, 'expired');
    expect(backend.stateLoads, 1);
    ctrl.dispose();
  });

  test('pace update sends exact versioned payload and updates state', () async {
    final backend = _SceneBackend();
    final ctrl = DreamController(backend: () => backend, token: () => 't')
      ..state = DreamState.fromJson({
        'status': 'DREAM_ACTIVE',
        'dream_id': 'd1',
        'dream_mode': 'scenario',
        'scenario': {
          'script_id': 's1',
          'graph': {
            'pace': {'mode': 'guided', 'paused': false, 'version': 7},
          },
        },
      });

    await ctrl.changePace(mode: 'free', paused: true);
    expect(backend.paceCalls, 1);
    expect(backend.lastPaceMode, 'free');
    expect(backend.lastPacePaused, isTrue);
    expect(backend.lastPaceVersion, 7);
    expect(ctrl.state!.scenario!.pace!.mode, 'free');
    expect(ctrl.state!.scenario!.pace!.version, 8);
    ctrl.dispose();
  });

  test('malformed scene_card and galleries degrade cleanly', () {
    final parsed = DreamState.fromJson({
      'status': 'DREAM_ACTIVE',
      'scene_card': 'bad-payload',
      'galleries': ['not-a-map'],
      'symbolic_anchors': [
        {'label': '旧车票'},
        '雨声',
        '',
      ],
    });
    expect(parsed.sceneCard, isNull);
    expect(parsed.galleries, isEmpty);
    expect(parsed.symbolicAnchors, ['旧车票', '雨声']);
  });

  testWidgets('scene card hides internal tokens and dispatches choices', (
    tester,
  ) async {
    DreamSceneChoice? tapped;
    var saved = false;
    final card = DreamSceneCard.tryParse({
      'version': 1,
      'turn': 1,
      'dream_id': 'secret_dream_id',
      'token': 'secret_token_value',
      'chapter': '雨夜车站',
      'location': '候车厅',
      'time': '雨夜',
      'can_save': true,
      'status': [
        {'label': '随身物品', 'value': '蓝色车票'},
      ],
      'choices': [
        {'id': 'ask', 'action': 'fill', 'label': '问一问', 'text': '什么时候？'},
      ],
    })!;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DreamSceneCardView(
            c: YxPalette.light,
            card: card,
            busy: false,
            onChoice: (choice) => tapped = choice,
            onSave: () => saved = true,
          ),
        ),
      ),
    );
    expect(find.textContaining('secret_token_value'), findsNothing);
    expect(find.textContaining('secret_dream_id'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dream-choice-ask')));
    expect(tapped?.id, 'ask');
    await tester.tap(find.text('记下此处'));
    expect(saved, isTrue);
  });
}
