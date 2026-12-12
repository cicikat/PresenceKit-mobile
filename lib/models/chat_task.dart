import 'chat_artifact.dart';

enum ChatTaskState {
  queued,
  running,
  waitingUser,
  succeeded,
  failed,
  cancelled,
  unknown;

  bool get terminal => this == succeeded || this == failed || this == cancelled;
}

String? _key(Object? value) =>
    value is String &&
        value.isNotEmpty &&
        value.length <= 256 &&
        !RegExp(r'[\s\x00-\x1f]').hasMatch(value)
    ? value
    : null;

DateTime? _time(Object? value) =>
    value is num && value.isFinite && value > 0 && value < 253402300800
    ? DateTime.fromMillisecondsSinceEpoch((value * 1000).round())
    : null;

class ChatTaskReply {
  const ChatTaskReply(
    this.id,
    this.turnId,
    this.text,
    this.artifacts,
    this.at,
    this.delivered,
  );
  final String id, turnId, text;
  final List<ChatArtifact> artifacts;
  final DateTime at;
  final bool delivered;

  static ChatTaskReply? parse(Object? value) {
    if (value is! Map) return null;
    final id = _key(value['msg_id']);
    final turn = _key(value['turn_id']);
    final at = _time(value['ts']);
    final content = value['content'];
    final raw = value['artifacts'] ?? const [];
    if (id == null ||
        turn == null ||
        at == null ||
        content is! String ||
        raw is! List ||
        raw.length > ChatArtifact.maxPerTurn) {
      return null;
    }
    final artifacts = ChatArtifact.parseList(raw);
    if (artifacts.length != raw.length ||
        artifacts.map((a) => a.id).toSet().length != raw.length ||
        content.trim().isEmpty && artifacts.isEmpty) {
      return null;
    }
    return ChatTaskReply(
      id,
      turn,
      content.trim(),
      artifacts,
      at,
      _time(value['delivered_at']) != null,
    );
  }
}

class ChatTask {
  const ChatTask(
    this.id,
    this.requestId,
    this.turnId,
    this.revision,
    this.state,
    this.summary,
    this.created,
    this.reply,
  );
  final String id, requestId, summary;
  final String? turnId;
  final int revision;
  final ChatTaskState state;
  final DateTime created;
  final ChatTaskReply? reply;

  static ChatTask? parse(Object? value) {
    if (value is! Map) return null;
    final id = _key(value['task_id']);
    final request = _key(value['request_id']);
    final rev = value['revision'];
    final at = _time(value['created_at']);
    if (id == null || request == null || rev is! int || rev < 1 || at == null) {
      return null;
    }
    final state = switch (value['status']) {
      'queued' => ChatTaskState.queued,
      'running' => ChatTaskState.running,
      'waiting_user' => ChatTaskState.waitingUser,
      'succeeded' => ChatTaskState.succeeded,
      'failed' => ChatTaskState.failed,
      'cancelled' => ChatTaskState.cancelled,
      _ => ChatTaskState.unknown,
    };
    final turn = _key(value['turn_id']);
    final summary = value['summary'];
    final reply = state.terminal ? ChatTaskReply.parse(value['reply']) : null;
    return ChatTask(
      id,
      request,
      turn,
      rev,
      state,
      summary is String ? summary.trim() : '',
      at,
      reply != null && reply.turnId != turn && reply.id != turn ? reply : null,
    );
  }
}
