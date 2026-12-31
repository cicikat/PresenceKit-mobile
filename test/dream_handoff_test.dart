import 'package:flutter/material.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';
import 'dream_book_test.dart' show screen;
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/dream_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/services/backend_client.dart';

import 'dream_regression_test.dart' show DreamBackend;

Map<String, dynamic> snapshot(int revision, {String text = '雾中灯塔'}) => {
  'version': 1,
  'revision': revision,
  'messages': [
    {'role': 'user', 'content': '继续'},
    {'role': 'assistant', 'content': text},
  ],
};

DreamState active(Object? data, {String id = 'one', String mode = 'sandbox'}) =>
    DreamState.fromJson({
      'status': 'DREAM_ACTIVE',
      'dream_id': id,
      'dream_mode': mode,
      if (data != null) 'handoff': data,
    });

class _Backend extends DreamBackend {
  DreamState current = active(snapshot(3));
  final writes = <(String, int, String)>[];
  String? narrative;
  bool conflict = false;
  bool offline = false;

  @override
  Future<DreamState> loadDreamState({
    required String token,
    String? charId,
  }) async {
    if (offline) throw const BackendException('offline');
    return current;
  }

  @override
  Future<DreamChatResponse> sendDreamHandoff(
    String message, {
    required String token,
    required String dreamId,
    required int revision,
  }) async {
    writes.add((dreamId, revision, message));
    if (narrative != null) {
      current = active(snapshot(4, text: narrative!));
      return DreamChatResponse.fromJson({
        'dream_id': dreamId,
        'reply': narrative!,
        'segments': [
          {'type': 'do', 'text': '推门'},
          {'type': 'say', 'text': '请进'},
        ],
      });
    }
    current = active(snapshot(4, text: '看见了船'));
    if (conflict || offline) {
      throw const BackendException('stale', statusCode: 409);
    }
    return DreamChatResponse.fromJson({'dream_id': dreamId, 'reply': ''});
  }
}

void main() {
  testWidgets(
    'live narrative stays rendered through final sync and reopening',
    (tester) async {
      final b = _Backend()..narrative = '<do>推门</do><say><hl>请进</hl></say>';
      final c = DreamController(backend: () => b, token: () => 'test');
      addTearDown(c.dispose);
      await c.loadState();
      await tester.pumpWidget(screen(c, DreamLayout.classic, () {}));
      c.send('继续');
      await tester.pump();
      expect(c.messages.last.segments!.single.type, 'do');
      c.finishReveal();
      await tester.pump();
      expect(c.messages.last.segments!.single.type, 'say');
      c.finishReveal();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.sending, isFalse);
      for (var i = 0; i < 2; i++) {
        expect(c.messages.last.segments!.map((s) => s.type), ['do', 'say']);
        expect(find.text('推门'), findsOneWidget);
        expect(find.text('请进'), findsOneWidget);
        expect(find.textContaining('<'), findsNothing);
        if (i == 0) {
          c.invalidateLocalSession(clearSettings: false);
          await c.loadState();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
    },
  );

  testWidgets(
    'choice list scrolls without pushing out the composer and retry works',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final b = _Backend()
        ..current = DreamState.fromJson({
          'status': 'DREAM_ACTIVE',
          'dream_id': 'one',
          'dream_mode': 'sandbox',
          'handoff': snapshot(2),
          'scene_card': {
            'version': 1,
            'choices': [
              for (int i = 0; i < 24; i++)
                {
                  'id': 'fill$i',
                  'action': 'fill',
                  'label': '选择第$i条',
                  'text': '草稿$i',
                },
            ],
          },
        });
      final c = DreamController(backend: () => b, token: () => 'test');
      addTearDown(c.dispose);
      await c.loadState();
      await tester.pumpWidget(screen(c, DreamLayout.classic, () {}));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('dream-choice-fill0')));
      await tester.pump();
      expect(find.text('草稿0'), findsOneWidget);
      b.offline = true;
      await c.loadState();
      await tester.pump();
      expect(c.handoffReadOnly, isTrue);
      b.offline = false;
      await tester.tap(find.text('刷新'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.handoffReadOnly, isFalse);
      expect(find.text('草稿0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'user tags are literal and truncated assistant tags preserve speech',
    () {
      final data = snapshot(3, text: '<env>天亮了</env><say>早安');
      data['messages'][0]['content'] = '<say>原文</say>';
      final rows = active(data).handoff!.messages;
      expect(rows.first.text, '<say>原文</say>');
      expect(rows.first.segments, isNull);
      expect(rows.last.segments!.map((s) => s.text), ['天亮了', '早安']);
    },
  );

  test('rejects unsafe mode, private lane, malformed or oversized tails', () {
    for (final data in [
      {...snapshot(1), 'version': 2},
      snapshot(-1),
      snapshot(1, text: 'a' * 6000),
      {
        ...snapshot(1),
        'messages': [
          {'role': 'assistant', 'content': 'x'},
        ],
      },
      {
        ...snapshot(1),
        'messages': [
          {'role': 'user', 'content': 'ok'},
          {'role': 'kp', 'content': 'secret'},
        ],
      },
    ]) {
      expect(active(data).handoff, isNull);
    }
    for (final mode in ['rpg', 'future']) {
      expect(active(snapshot(1), mode: mode).handoff, isNull);
    }
  });

  testWidgets('polls restore one branch without enter, duplicate or rewind', (
    tester,
  ) async {
    final backend = _Backend();
    final c = DreamController(backend: () => backend, token: () => 'test');
    addTearDown(c.dispose);
    await c.loadState();
    final first = c.messages.first;
    await c.loadState();
    expect(c.messages.first, same(first));
    expect(c.messages.map((m) => m.text), ['继续', '雾中灯塔']);
    c.send('追上去');
    await tester.pump();
    expect(backend.writes, [('one', 3, '追上去')]);
    expect(c.messages.last.text, '看见了船');
    backend.current = active(snapshot(2));
    await c.loadState();
    expect(c.messages.last.text, '看见了船');
    backend.current = active(null, id: 'another');
    await c.loadState();
    expect(c.messages, isEmpty);
    expect(c.handoffReadOnly, isTrue);
    c.send('不能发出');
    expect(backend.writes, hasLength(1));
    expect(backend.enters, 0);
  });

  testWidgets('conflict refreshes once and never replays uncertain delivery', (
    tester,
  ) async {
    final backend = _Backend()..conflict = true;
    final c = DreamController(backend: () => backend, token: () => 'test');
    addTearDown(c.dispose);
    await c.loadState();
    c.send('上船');
    await tester.pump();
    expect(c.composerDraft, '上船');
    expect(c.handoffChanged, isTrue);
    expect(c.messages.last.text, '看见了船');
    backend.offline = true;
    c.send('靠岸');
    await tester.pump();
    expect(c.handoffReadOnly, isTrue);
    c.send('不能重试');
    backend.offline = false;
    await c.loadState();
    expect(c.handoffReadOnly, isFalse);
    expect(c.messages, hasLength(2));
    expect(backend.writes, [('one', 3, '上船'), ('one', 4, '靠岸')]);
    expect(backend.enters, 0);
  });
}
