import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/tool_activity.dart';

DateTime _ts(int second) => DateTime(2026, 12, 3, 10, 0, second);

ChatMessage _tool(
  String text,
  DateTime at, {
  String? turnId,
  int? seq,
}) => ChatMessage(
  role: 'tool',
  text: text,
  time: '10:00',
  timestamp: at,
  turnId: turnId,
  toolActivity: ToolActivity(
    eventId: 'e-$text',
    chainId: 'c-$text',
    characterId: 'ch',
    name: text,
    status: 'success',
    turnId: turnId,
    seq: seq,
  ),
);

ChatMessage _row(
  String role,
  String text,
  DateTime at, {
  String? turnId,
  String? userTurnId,
}) => ChatMessage(
  role: role,
  text: text,
  time: '10:00',
  timestamp: at,
  turnId: turnId,
  userTurnId: userTurnId,
);

List<String> _texts(List<ChatMessage> rows) =>
    rows.map((row) => row.text).toList();

void main() {
  test('user_turn_id parses as its own field and never becomes turn_id', () {
    final unanswered = ChatLogEntry.fromJson({
      'time': '10:00',
      'user': 'question',
      'assistant': '',
      'user_turn_id': 'lineage-1',
    });
    expect(unanswered.turnId, isNull);
    expect(unanswered.userTurnId, 'lineage-1');

    // Both ids present: they stay distinct, canonical wins nothing here —
    // the fields are simply carried side by side.
    final answered = ChatLogEntry.fromJson({
      'time': '10:00',
      'turn_id': 'canonical',
      'user_turn_id': 'user-only',
      'user': 'question',
      'assistant': 'answer',
    });
    expect(answered.turnId, 'canonical');
    expect(answered.userTurnId, 'user-only');

    final empty = ChatLogEntry.fromJson({
      'time': '10:00',
      'user': 'question',
      'assistant': '',
      'user_turn_id': '',
    });
    expect(empty.userTurnId, isNull);
  });

  test('[tool, turn] arrival order renders user -> tool -> assistant', () {
    // Backend /chat-log order() emits the tool entry adjacent BEFORE the
    // merged turn entry: (anchor, 1) for tool, (anchor, 2) for the turn.
    final rows = orderRowsByTurnGroups(
      [
        _tool('tool-a', _ts(10), turnId: 't1', seq: 1),
        _row('you', 'question', _ts(5), turnId: 't1'),
        _row('him', 'answer', _ts(40), turnId: 't1'),
      ],
      (row) => row.timestamp,
    );
    expect(_texts(rows), ['question', 'tool-a', 'answer']);
  });

  test('73: background reply follows intervening chat', () {
    final rows = orderRowsByTurnGroups([
      _tool('check', _ts(10), turnId: 'query_a', seq: 1),
      _row('you', 'question', _ts(5), turnId: 'query_a'),
      _row('him', 'result', _ts(40), turnId: 'query_a'),
      _row('you', 'update', _ts(20), turnId: 'b'),
    ], (row) => row.timestamp);
    expect(_texts(rows), ['question', 'check', 'update', 'result']);
  });

  test('grouped tools keep seq order between user and assistant', () {
    final rows = orderRowsByTurnGroups(
      [
        _tool('tool-b', _ts(20), turnId: 't1', seq: 2),
        _tool('tool-a', _ts(10), turnId: 't1', seq: 1),
        _row('you', 'question', _ts(5), turnId: 't1'),
        _row('reasoning', 't1', _ts(40), turnId: 't1'),
        _row('him', 'answer', _ts(41), turnId: 't1'),
      ],
      (row) => row.timestamp,
    );
    expect(_texts(rows), ['question', 'tool-a', 'tool-b', 't1', 'answer']);
  });

  test('unanswered turn groups its tools through user_turn_id only', () {
    // No assistant footer -> no canonical turn_id on the turn entry; the
    // user row carries only userTurnId, the tool row carries the matching
    // lineage id as its own turnId. The tool must still land after the
    // user bubble even though it arrived first and the user row's clock
    // (minute-precision fallback) is later than the tool's start.
    final rows = orderRowsByTurnGroups(
      [
        _tool('tool-a', _ts(10), turnId: 'lineage-1', seq: 1),
        _row('you', 'question', _ts(59), userTurnId: 'lineage-1'),
      ],
      (row) => row.timestamp,
    );
    expect(_texts(rows), ['question', 'tool-a']);
    expect(rows.first.turnId, isNull);
    expect(rows.first.userTurnId, 'lineage-1');
  });

  test('canonical turn_id is the grouping key when both ids exist', () {
    // The tool belongs to the canonical turn; a stray row keyed only by
    // the differing user_turn_id value must not be pulled into the group.
    final rows = orderRowsByTurnGroups(
      [
        _tool('tool-a', _ts(10), turnId: 'canonical', seq: 1),
        _row(
          'you',
          'question',
          _ts(5),
          turnId: 'canonical',
          userTurnId: 'user-only',
        ),
        _row('him', 'answer', _ts(40), turnId: 'canonical'),
        _row('you', 'stray', _ts(50), userTurnId: 'user-only'),
      ],
      (row) => row.timestamp,
    );
    expect(_texts(rows), ['question', 'tool-a', 'answer', 'stray']);
  });

  test('ungrouped rows keep their own clock position between groups', () {
    final rows = orderRowsByTurnGroups(
      [
        _row('you', 'q2', _ts(50), turnId: 't2'),
        _tool('auto-tool', _ts(30)),
        _tool('tool-a', _ts(10), turnId: 't1', seq: 1),
        _row('you', 'q1', _ts(5), turnId: 't1'),
        _row('him', 'a1', _ts(20), turnId: 't1'),
        _row('him', 'a2', _ts(55), turnId: 't2'),
      ],
      (row) => row.timestamp,
    );
    expect(_texts(rows), ['q1', 'tool-a', 'a1', 'auto-tool', 'q2', 'a2']);
  });
}
