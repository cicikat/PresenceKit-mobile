import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/app_models.dart';
import '../../models/chat_task.dart';
import '../../models/session_scope.dart';
import '../../services/backend_client.dart';
import 'chat_runtime_state.dart';

/// A scoped view of server-owned jobs. Never dispatches chat or tools.
class ChatTasks {
  ChatTasks(this.runtime, this.accept, this.changed);

  final ChatRuntimeState runtime;
  final void Function(String) accept;
  final VoidCallback changed;
  final _jobs = <String, _Job>{};
  Timer? _timer;
  Future<void>? _flight;
  int _epoch = 0;
  int _backoff = 0;
  bool _again = false;
  VoiceInputScope? _grant;
  String? _token;

  bool get _active => !runtime.session.disposed && runtime.pollingEnabled;
  bool _same(VoiceInputScope stamp, String token) =>
      token == runtime.accessToken &&
      stamp.origin == runtime.deliveryOrigin() &&
      stamp.grant.ownerId == runtime.deliveryOwner() &&
      stamp.grant.charId == runtime.deliveryCharId() &&
      stamp.grant.domain == 'reality' &&
      stamp.grant.sessionId.trim().isNotEmpty &&
      !stamp.grant.isExpired &&
      stamp.matches(runtime.voiceScope?.call());

  bool _visible(ChatTask task) {
    final c = runtime.conversationControl;
    return !c.hiddenRequests.contains(task.requestId) &&
        !c.hidden.contains(task.turnId) &&
        !c.hidden.contains(task.reply?.turnId) &&
        !c.hidden.contains(task.reply?.id);
  }

  void stop({bool clear = false}) {
    _timer?.cancel();
    _timer = null;
    _epoch++;
    _flight = null;
    _again = false;
    _backoff = 0;
    if (clear) {
      _jobs.clear();
      _grant = null;
      _token = null;
    }
  }

  void schedule([Duration delay = const Duration(seconds: 2)]) {
    if (!_active || runtime.voiceScope == null) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(sync()));
  }

  Future<void> sync() {
    final stamp = runtime.voiceScope?.call();
    final token = runtime.accessToken;
    if (!_active || stamp == null || token == null || !_same(stamp, token)) {
      return Future.value();
    }
    if (!_sameScope(stamp, token)) {
      stop(clear: true);
      _grant = stamp;
      _token = token;
    }
    _timer?.cancel();
    final previous = _flight;
    if (previous != null) {
      _again = true;
      return previous;
    }
    final epoch = _epoch;
    final backend = runtime.backend();
    bool current() =>
        epoch == _epoch &&
        _active &&
        _same(stamp, token) &&
        identical(backend, runtime.backend());
    return _flight = _read(backend, stamp, token, current).whenComplete(() {
      if (epoch != _epoch) return;
      _flight = null;
      if (!_active) return;
      if (_again) {
        _again = false;
        schedule(Duration.zero);
      } else if (_backoff > 0) {
        schedule(Duration(seconds: 1 << _backoff));
      } else if (_jobs.values.any((job) => _visible(job.task) && job.follow)) {
        schedule(const Duration(seconds: 4));
      } else if (runtime.taskAcceptances.isNotEmpty) {
        schedule(const Duration(seconds: 6));
      }
    });
  }

  bool _sameScope(VoiceInputScope stamp, String token) =>
      _token == token && stamp.matches(_grant);

  Future<void> _read(
    BackendClient backend,
    VoiceInputScope stamp,
    String token,
    bool Function() current,
  ) async {
    try {
      final rows = await backend.chatTasks(
        token: token,
        sessionId: stamp.grant.sessionId,
        stillCurrent: current,
      );
      if (!current()) return;
      final seen = <String>{};
      for (final task in rows) {
        if (!_visible(task)) continue;
        final job = _jobs.putIfAbsent(task.id, () => _Job(task));
        if (!job.apply(task)) {
          if (task.requestId == job.task.requestId) seen.add(task.id);
          continue;
        }
        seen.add(task.id);
        final signal = runtime.taskAcceptances[task.requestId];
        if (runtime.outboxRows.containsKey(task.requestId) || signal != null) {
          accept(task.requestId);
          if (signal != null && !signal.isCompleted) signal.complete(null);
        }
      }
      final wasPopulated = _jobs.isNotEmpty;
      _jobs.removeWhere(
        (id, job) =>
            !_visible(job.task) ||
            job.task.state.terminal && !seen.contains(id),
      );
      for (final job in _jobs.values) {
        if (!seen.contains(job.task.id) && !job.task.state.terminal) {
          job.offline = true;
        }
      }
      if (wasPopulated) changed();
      var failedAck = false;
      for (final id in seen) {
        final job = _jobs[id]!;
        if (!current() || !_visible(job.task)) return;
        final reply = job.task.reply;
        if (reply == null || job.acknowledged) continue;
        try {
          job.acknowledged = await _ack(
            backend,
            stamp,
            token,
            job.task,
            reply,
            () => current() && _visible(job.task),
          );
          failedAck |= !job.acknowledged;
        } catch (_) {
          failedAck = true;
        }
      }
      if (current()) {
        if (failedAck) {
          _delay();
        } else {
          _backoff = 0;
        }
      }
    } catch (error) {
      if (!current()) return;
      if (error is BackendException && [401, 403].contains(error.statusCode)) {
        stop(clear: true);
        changed();
        return;
      }
      for (final job in _jobs.values) {
        if (!job.task.state.terminal) job.offline = true;
      }
      if (_jobs.isNotEmpty) changed();
      if (error is! BackendException || error.statusCode != 404) _delay();
    }
  }

  void _delay() {
    if (_backoff < 5) _backoff++;
  }

  Future<bool> _ack(
    BackendClient backend,
    VoiceInputScope stamp,
    String token,
    ChatTask task,
    ChatTaskReply reply,
    bool Function() current,
  ) async {
    final grant = stamp.grant;
    final settings = runtime.settings;
    if (!current()) return false;
    await settings.stashPendingMobileEnvelopes(
      [
        {
          'id': reply.id,
          'turn_id': reply.turnId,
          'request_id': task.requestId,
          'user_id': grant.ownerId,
          'char_id': grant.charId,
          'content': reply.text,
          'artifacts': [for (final a in reply.artifacts) a.toJson()],
          'timestamp': reply.at.millisecondsSinceEpoch / 1000,
        },
      ],
      origin: stamp.origin,
      owner: grant.ownerId,
    );
    if (!current()) return false;
    final accepted = await settings.peekPendingMobileEnvelopes(
      origin: stamp.origin,
      owner: grant.ownerId,
      charId: grant.charId,
    );
    if (!current() ||
        !accepted.any(
          (m) =>
              m.replayable &&
              m.origin == stamp.origin &&
              m.owner == grant.ownerId &&
              m.charId == grant.charId &&
              m.requestId == task.requestId &&
              m.turnId == reply.turnId &&
              m.id == reply.id &&
              m.content == reply.text &&
              listEquals(
                m.artifacts.map((a) => a.id).toList(),
                reply.artifacts.map((a) => a.id).toList(),
              ),
        )) {
      return false;
    }
    return backend.acknowledgeTaskReply(
      taskId: task.id,
      messageId: reply.id,
      sessionId: grant.sessionId,
      token: token,
      stillCurrent: current,
    );
  }

  List<ChatMessage> project(List<ChatMessage> source) {
    final stamp = _grant;
    final token = _token;
    final authorized = stamp != null && token != null && _same(stamp, token);
    final jobs = authorized
        ? _jobs.values.where((j) => _visible(j.task)).toList()
        : const <_Job>[];
    final taskIds = jobs.map((j) => j.task.id).toSet();
    final messages = <String>{};
    final added = <ChatMessage>[];
    for (final job in jobs) {
      added.add(job.card);
      final reply = job.task.reply;
      if (reply == null ||
          messages.contains(reply.id) ||
          messages.contains(reply.turnId)) {
        continue;
      }
      messages.addAll([reply.id, reply.turnId]);
      added.addAll(job.completion);
    }
    final normal = <ChatMessage>[];
    for (final row in source) {
      final activity = row.toolActivity;
      final id = activity?.taskId;
      if (id != null && activity != null) {
        // Activity is lineage, not execution evidence. Even a recorded tool
        // error cannot turn that job into a failure before status readback.
        if (authorized &&
            activity.characterId == stamp.grant.charId &&
            !_jobs.containsKey(id) &&
            taskIds.add(id)) {
          final pending = ChatTask(
            id,
            activity.requestId ?? '',
            activity.turnId,
            0,
            ChatTaskState.unknown,
            activity.summary ?? '',
            row.timestamp,
            null,
          );
          if (_visible(pending)) {
            normal.add(
              ChatMessage(
                id: row.id,
                role: 'task',
                text: '',
                time: row.time,
                timestamp: row.timestamp,
                task: pending,
                taskUnavailable: true,
              ),
            );
          }
        }
        continue;
      }
      if (row.role != 'him' || !messages.contains(row.turnId)) normal.add(row);
    }
    // Keep the existing causal ordering of all non-task rows, including split turns.
    final projected = <ChatMessage>[];
    added.sort((a, b) {
      final order = a.timestamp.compareTo(b.timestamp);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
    int index = 0;
    for (final row in normal) {
      while (index < added.length &&
          added[index].timestamp.isBefore(row.timestamp)) {
        projected.add(added[index++]);
      }
      projected.add(row);
    }
    projected.addAll(added.skip(index));
    return projected;
  }
}

class _Job {
  _Job(this.task);
  ChatTask task;
  bool acknowledged = false;
  bool offline = false;
  int missingReply = 0;
  bool get follow =>
      !task.state.terminal ||
      task.state.terminal && task.reply == null && missingReply < 15 ||
      task.reply != null && !acknowledged;
  late final _anchor = ChatMessage(
    role: 'task',
    time: '',
    text: '',
    timestamp: task.created,
  );
  ChatMessage get card => ChatMessage(
    id: _anchor.id,
    role: 'task',
    time: '',
    text: '',
    timestamp: _anchor.timestamp,
    task: task,
    taskUnavailable: offline,
  );
  late final List<ChatMessage> completion = _replyRows(task.reply!);

  bool apply(ChatTask next) {
    if (task.requestId != next.requestId ||
        task.revision > next.revision ||
        (task.state.terminal && next.state != task.state) ||
        (task.revision == next.revision && next.state != task.state) ||
        (task.reply != null &&
            (task.reply!.id != next.reply?.id ||
                task.reply!.turnId != next.reply?.turnId))) {
      return false;
    }
    task = next;
    offline = false;
    if (task.state.terminal && task.reply == null) missingReply++;
    acknowledged |= task.reply?.delivered ?? false;
    return true;
  }

  List<ChatMessage> _replyRows(ChatTaskReply reply) {
    final envelope = PendingMobileEnvelope(
      content: reply.text,
      id: reply.id,
      turnId: reply.turnId,
      timestamp: reply.at,
      artifacts: reply.artifacts,
    );
    return [
      if (reply.text.isNotEmpty) envelope.toChatMessage(),
      if (envelope.toArtifactMessage() case final item?) item,
    ];
  }
}
