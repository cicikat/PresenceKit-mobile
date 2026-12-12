class ToolActivity {
  const ToolActivity({
    required this.eventId,
    required this.chainId,
    required this.characterId,
    required this.name,
    required this.status,
    this.turnId,
    this.taskId,
    this.requestId,
    this.seq,
    this.summary,
  });
  final String eventId;
  final String chainId;
  final String characterId;
  final String name;
  final String status;

  /// Human-readable one-liner the acting model attached to this call
  /// (backend `summary`/`purpose` event field), when present. Preferred
  /// over the raw tool [name] for display; the backend does not send it
  /// yet, so this is a forward-compatible consumer with [name] fallback.
  final String? summary;

  /// What the flow shows for this activity: the model's own summary
  /// when it provided one, otherwise the raw tool name.
  String get displayLabel => summary ?? name;

  /// Key that groups activities of one turn into a single flow bar:
  /// the turn when the server groups by turn, else the chain, else the
  /// event itself (a standalone activity is its own group).
  String get groupKey => turnId ?? chainId;

  /// Whether [other] belongs to the same turn/chain group as this
  /// activity. Standalone activities (no turn, no chain) never group
  /// with anything, not even each other.
  bool sameGroup(ToolActivity? other) {
    if (other == null || characterId != other.characterId) return false;
    final key = groupKey;
    return key.isNotEmpty && key == other.groupKey;
  }

  /// Turn this activity belongs to, when the server groups it into a turn
  /// (Phase B display projection). Null for standalone (e.g. autonomy)
  /// activities, which keep their own timestamp position.
  final String? turnId;
  final String? taskId;

  /// Request that produced this activity, when the server provides it.
  final String? requestId;

  /// Monotonic execution order within the turn/chain, when provided.
  /// Preferred over the raw timestamp for ordering grouped activities.
  final int? seq;

  static ToolActivity? tryParse(Object? value) {
    if (value is! Map || value['source'] != 'reality') return null;
    String field(String key) =>
        value[key] is String ? (value[key] as String).trim() : '';
    if (field('event_id').isEmpty ||
        field('tool_name').isEmpty ||
        field('char_id').isEmpty) {
      return null;
    }
    final summary = field('summary').isNotEmpty
        ? field('summary')
        : field('purpose');
    return ToolActivity(
      eventId: field('event_id'),
      chainId: field('chain_id'),
      characterId: field('char_id'),
      name: field('tool_name'),
      status: field('status'),
      turnId: field('turn_id').isEmpty ? null : field('turn_id'),
      taskId: field('task_id').isEmpty ? null : field('task_id'),
      requestId: field('request_id').isEmpty ? null : field('request_id'),
      seq: value['seq'] is num ? (value['seq'] as num).toInt() : null,
      summary: summary.isEmpty ? null : summary,
    );
  }

  bool sameChain(ToolActivity? other) =>
      other != null &&
      chainId.isNotEmpty &&
      chainId == other.chainId &&
      characterId == other.characterId;
}
