// Turn-group ordering for chat history rows, extracted verbatim from
// chat_controller.dart in the Phase 1 split. Pure top-level helper: it
// only depends on the ChatMessage model.

import '../../models/app_models.dart';

/// Causal turn grouping takes precedence over raw timestamps and over
/// arrival order. The backend `/chat-log` contract returns a turn's tool
/// activity adjacent BEFORE its merged turn entry (its `order()` ranks
/// tool `(anchor, 1, ...)` ahead of the turn `(anchor, 2, ...)`), so the
/// flat row list arrives as [tool, user, assistant]; the in-group rank
/// below re-seats the tool between the user bubble and the reply —
/// user -> tool (by seq) -> reasoning -> assistant — regardless of the
/// order rows arrived in. Rows that share a grouping key stay together,
/// anchored at the group's earliest clock, even when a tool started in
/// an earlier minute than the reply completed. Rows without a key keep
/// their own clock position, and any remaining tie falls back to the
/// server-provided order, so a missing timestamp can never reverse a
/// row past a later one.
///
/// The grouping key is the canonical turnId when present, otherwise the
/// read-only userTurnId (GPT review, option 1): an unanswered turn has
/// no assistant footer and therefore no canonical turn_id, but its user
/// footer lineage id still matches the turn_id its tool rows carry, so
/// the group closes. userTurnId is never promoted into turnId itself.
List<ChatMessage> orderRowsByTurnGroups(
  List<ChatMessage> input,
  DateTime Function(ChatMessage) clock,
) {
  String? groupKey(ChatMessage row) {
    if (row.role != 'tool' &&
        row.role != 'you' &&
        row.turnId?.startsWith('query_') == true) {
      return null;
    }
    if (row.turnId?.isNotEmpty == true) return row.turnId;
    if (row.userTurnId?.isNotEmpty == true) return row.userTurnId;
    return null;
  }

  final anchors = <String, DateTime>{};
  // Only explicit tool lineage requires a causal group. Without such a link,
  // retain each row's server epoch so unrelated tools can stay between a user
  // message and its later reply without inventing a turn association.
  final toolGroups = input
      .where((row) => row.role == 'tool')
      .map(groupKey)
      .whereType<String>()
      .toSet();
  for (final row in input) {
    final turn = groupKey(row);
    if (turn == null || !toolGroups.contains(turn)) continue;
    final value = clock(row);
    final current = anchors[turn];
    if (current == null || value.isBefore(current)) anchors[turn] = value;
  }
  int rank(ChatMessage row) => switch (row.role) {
    'you' => 0,
    'tool' => 1,
    'reasoning' => 2,
    _ => 3,
  };
  DateTime anchorOf(ChatMessage row) {
    final key = groupKey(row);
    return (key != null ? anchors[key] : null) ?? clock(row);
  }

  final indexed = input.asMap().entries.toList();
  indexed.sort((a, b) {
    final compared = anchorOf(a.value).compareTo(anchorOf(b.value));
    if (compared != 0) return compared;
    final left = a.value;
    final right = b.value;
    final leftKey = groupKey(left);
    if (leftKey != null && leftKey == groupKey(right)) {
      final byRank = rank(left).compareTo(rank(right));
      if (byRank != 0) return byRank;
      if (left.role == 'tool' && right.role == 'tool') {
        final leftSeq = left.toolActivity?.seq;
        final rightSeq = right.toolActivity?.seq;
        if (leftSeq != null && rightSeq != null) {
          final bySeq = leftSeq.compareTo(rightSeq);
          if (bySeq != 0) return bySeq;
        }
        final byClock = clock(left).compareTo(clock(right));
        if (byClock != 0) return byClock;
      }
    }
    return a.key.compareTo(b.key);
  });
  return indexed.map((entry) => entry.value).toList();
}
