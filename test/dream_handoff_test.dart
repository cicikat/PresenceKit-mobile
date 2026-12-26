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
    current = active(snapshot(4, text: '看见了船'));
    if (conflict || offline) {
      throw const BackendException('stale', statusCode: 409);
    }
    return DreamChatResponse.fromJson({'dream_id': dreamId, 'reply': ''});
  }
}

void main() {
  test('rejects unsafe mode, private lane, malformed or oversized tails', () {
    for (final data in [
      {...snapshot(1), 'version': 2},
      snapshot(-1),
      snapshot(1, text: 'a' * 6000),
      {...snapshot(1), 'messages': [{'role': 'assistant', 'content': 'x'}]},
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
