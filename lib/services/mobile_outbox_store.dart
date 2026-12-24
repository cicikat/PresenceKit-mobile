import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/app_models.dart';
import '../models/screen_context.dart';

enum OutboxState {
  queued,
  sending,
  outcomeUnknown,
  retryableFailed,
  blocked,
  skipped,
  expired,
  cancelled,
}

class OutboxEntry {
  OutboxEntry({
    required this.requestId,
    required this.scope,
    required this.sequence,
    required this.createdAt,
    required this.text,
    DateTime? queuedAt,
    this.replyTo,
    this.files = const [],
    this.caption = '',
    this.voiceReceipt,
    this.state = OutboxState.queued,
    this.statusCode,
  }) : queuedAt = queuedAt ?? createdAt;

  final String requestId;
  final String scope;
  final int sequence;
  final DateTime createdAt;
  final DateTime queuedAt;
  bool get locallyStopped =>
      state == OutboxState.expired || state == OutboxState.cancelled;
  // Terminal local failures stay available to diagnostics, not the next chat view.
  bool get hiddenOnRestore =>
      locallyStopped ||
      state == OutboxState.blocked ||
      state == OutboxState.retryableFailed ||
      state == OutboxState.skipped;
  final String text;
  final ReplyTarget? replyTo;
  final List<PickedUploadFile> files;
  final String caption;
  final String? voiceReceipt;
  final OutboxState state;
  final int? statusCode;

  OutboxEntry withState(
    OutboxState value, {
    int? statusCode,
    DateTime? queuedAt,
  }) => OutboxEntry(
    requestId: requestId,
    scope: scope,
    sequence: sequence,
    createdAt: createdAt,
    queuedAt: queuedAt ?? this.queuedAt,
    text: text,
    replyTo: replyTo,
    files: files,
    caption: caption,
    voiceReceipt: voiceReceipt,
    state: value,
    statusCode: statusCode ?? this.statusCode,
  );

  Map<String, Object?> _wirePayload() => {
    'text': text,
    'reply_to': replyTo?.toJson(),
    'files': [
      for (final file in files)
        {'name': file.name, 'bytes': base64Encode(file.bytes)},
    ],
    'caption': caption,
    'voice_receipt': voiceReceipt,
  };

  Map<String, Object?> toJson() {
    final payload = _wirePayload();
    return {
      'request_id': requestId,
      'scope': scope,
      'local_seq': sequence,
      'created_at': createdAt.toUtc().toIso8601String(),
      'queued_at': queuedAt.toUtc().toIso8601String(),
      'payload_digest': _digest(payload),
      ...payload,
      'state': state.name,
      'status_code': statusCode,
    };
  }

  static String _digest(Map<String, Object?> payload) =>
      sha256.convert(utf8.encode(jsonEncode(payload))).toString();

  factory OutboxEntry.fromJson(Map<String, dynamic> json) {
    final quote = json['reply_to'] as Map<String, dynamic>?;
    final state = OutboxState.values.byName(json['state'] as String);
    final row = OutboxEntry(
      requestId: json['request_id'] as String,
      scope: json['scope'] as String,
      sequence: json['local_seq'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
      queuedAt: DateTime.parse(
        (json['queued_at'] ?? json['created_at']) as String,
      ),
      text: json['text'] as String,
      replyTo: quote == null
          ? null
          : ReplyTarget(
              text: quote['text'] as String,
              timestamp: DateTime.fromMillisecondsSinceEpoch(
                ((quote['ts'] as num) * 1000).round(),
              ),
              messageId: quote['message_id'] as String?,
              focusText: quote['focus_text'] as String?,
              segmentIndex: quote['segment_index'] as int?,
            ),
      files: [
        for (final file in json['files'] as List<dynamic>)
          PickedUploadFile(
            name: file['name'] as String,
            bytes: base64Decode(file['bytes'] as String),
          ),
      ],
      caption: json['caption'] as String,
      voiceReceipt: json['voice_receipt'] as String?,
      state: state == OutboxState.sending ? OutboxState.outcomeUnknown : state,
      statusCode: json['status_code'] as int?,
    );
    if (_digest(row._wirePayload()) != json['payload_digest']) {
      throw const FormatException('outbox_payload_digest');
    }
    return row;
  }
}

/// The write callback must complete only after an atomic durable commit.
/// All reads and transactions are serialized, including across UI generations.
class MobileOutboxStore {
  MobileOutboxStore(this._read, this._write);
  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;

  static const maxEntries = 100;
  static const maxSnapshotBytes = 64 * 1024 * 1024;

  Future<void> _tail = Future.value();
  List<OutboxEntry>? _entries;
  Set<String> _hidden = {};
  int _sequence = 0;
  int corruptEntries = 0;

  Future<T> _run<T>(Future<T> Function(List<OutboxEntry>) action) {
    final result = _tail.then((_) async {
      if (_entries == null) {
        final raw = await _read();
        final rows = <OutboxEntry>[];
        var corrupt = 0;
        if (raw != null) {
          final snapshot = jsonDecode(raw) as Map<String, dynamic>;
          if (snapshot['version'] != 1) {
            throw const FormatException('outbox_version');
          }
          _sequence = snapshot['sequence'] as int;
          final hidden = snapshot['hidden_unanswered'];
          if (hidden is List) _hidden = hidden.whereType<String>().toSet();
          final seen = <String>{};
          for (final item in snapshot['entries'] as List<dynamic>) {
            try {
              final row = OutboxEntry.fromJson(item as Map<String, dynamic>);
              if (row.sequence <= 0 ||
                  row.sequence > _sequence ||
                  row.requestId.isEmpty ||
                  row.scope.isEmpty ||
                  !seen.add(row.requestId)) {
                throw const FormatException('outbox_entry');
              }
              rows.add(row);
            } on Exception {
              corrupt++;
            } on TypeError {
              corrupt++;
            }
          }
          rows.sort((a, b) => a.sequence.compareTo(b.sequence));
          corrupt += (snapshot['corrupt_entries'] as int?) ?? 0;
        }
        corruptEntries = corrupt;
        _entries = rows;
      }
      return action(_entries!);
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<void> _commit(
    List<OutboxEntry> rows,
    int sequence, {
    String? hide,
  }) async {
    final hidden = {..._hidden, if (hide != null) hide};
    final snapshot = jsonEncode({
      'version': 1,
      if (hidden.isNotEmpty) 'hidden_unanswered': hidden.toList(),
      'sequence': sequence,
      'corrupt_entries': corruptEntries,
      'entries': rows.map((row) => row.toJson()).toList(),
    });
    if (utf8.encode(snapshot).length > maxSnapshotBytes) {
      throw StateError('outbox_capacity');
    }
    await _write(snapshot);
    _hidden = hidden;
    _sequence = sequence;
    _entries = rows;
  }

  Future<OutboxEntry> enqueue(OutboxEntry Function(int) create) =>
      _run((rows) async {
        if (rows.where((row) => !row.hiddenOnRestore).length >= maxEntries) {
          throw StateError('outbox_capacity');
        }
        final row = create(_sequence + 1);
        await _commit([...rows, row], row.sequence);
        return row;
      });

  Future<List<OutboxEntry>> readScope(String scope) =>
      _run((rows) async => rows.where((row) => row.scope == scope).toList());

  String _key(String scope, String? request, [ChatMessage? fallback]) {
    final fields = [
      scope,
      if (request != null)
        request
      else if (fallback != null) ...[
        fallback.dateKey,
        fallback.time,
        fallback.text,
        fallback.quotedText,
        fallback.userTurnId,
        for (final ref in fallback.mediaRefs) ref.sha256 ?? ref.filename,
      ],
    ];
    return sha256.convert(utf8.encode(jsonEncode(fields))).toString();
  }

  bool hiddenOnDevice(String scope, ChatMessage m) =>
      _hidden.isNotEmpty &&
      m.unanswered &&
      _hidden.contains(_key(scope, m.requestId, m));

  Future<void> hideUnanswered(String scope, ChatMessage m) =>
      _run((rows) async {
        if (!m.unanswered || m.turnId != null || m.role != 'you') return;
        await _commit(rows, _sequence, hide: _key(scope, m.requestId, m));
      });

  Future<bool> setState(
    OutboxEntry row,
    OutboxState? state, {
    bool requireCurrent = false,
    bool hideEcho = false,
    int? statusCode,
    DateTime? queuedAt,
  }) => _run((rows) async {
    final index = rows.indexWhere(
      (candidate) =>
          candidate.scope == row.scope && candidate.requestId == row.requestId,
    );
    if (index < 0) return false;
    if ((requireCurrent || state != null) &&
        (rows[index].state != row.state ||
            rows[index].queuedAt != row.queuedAt)) {
      return false;
    }
    if (state == OutboxState.queued &&
        rows[index].hiddenOnRestore &&
        rows.where((row) => !row.hiddenOnRestore).length >= maxEntries) {
      throw StateError('outbox_capacity');
    }
    final next = [...rows];
    if (state == null) {
      next.removeAt(index);
    } else {
      next[index] = row.withState(
        state,
        statusCode: statusCode,
        queuedAt: queuedAt,
      );
    }
    await _commit(
      next,
      _sequence,
      hide: hideEcho && state == null ? _key(row.scope, row.requestId) : null,
    );
    return true;
  });
}
