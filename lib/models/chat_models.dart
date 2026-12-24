// Domain model split from app_models.dart (Phase 2). Class bodies are
// verbatim; only the private top-level helpers were renamed to internal
// names in model_helpers.dart so sibling model files can share them.

import 'chat_artifact.dart';
import 'chat_task.dart';
import 'chat_history_display.dart';
import 'screen_context.dart';
import 'tool_activity.dart';
import 'model_helpers.dart';

class ChatMessage {
  ChatMessage({
    required this.role,
    required this.text,
    this.displayText,
    required String time,
    this.sticker,
    this.animate = false,
    this.segments,
    DateTime? timestamp,
    int? id,
    this.dateKey,
    this.quotedText,
    this.quotedLabel,
    this.retryReplyTo,
    this.unanswered = false,
    this.failed = false,
    this.uncertainSince,
    this.attachments = const [],
    this.uploadNote = '',
    this.toolActivity,
    this.task,
    this.taskUnavailable = false,
    this.turnId,
    this.userTurnId,
    this.requestId,
    this.mediaRefs = const [],
    this.artifacts = const [],
    this.retainOnRefresh = false,
  }) : id = id ?? _nextId++,
       timestamp = timestamp ?? DateTime.now(),
       time = time == '现在'
           ? modelFormatDateTime(timestamp ?? DateTime.now())
           : time;

  static int _nextId = 0;

  final int id;
  final String role;
  final String text;
  final String? displayText;
  final String time;
  final StickerPayload? sticker;
  final bool animate;
  final List<NarrativeSegment>? segments;
  final String? dateKey;
  final String? quotedText;
  final String? quotedLabel;

  /// Frozen wire payload, independent of the rendered quote.
  final ReplyTarget? retryReplyTo;
  final bool unanswered;
  final bool failed;

  /// Set while a send outcome is unknown (timeout or network error).
  final DateTime? uncertainSince;
  bool get uncertain => uncertainSince != null;
  final List<PickedUploadFile> attachments;
  final String uploadNote;
  final ToolActivity? toolActivity;
  final ChatTask? task;
  final bool taskUnavailable;

  /// Server identity, independent of the text rendered for an upload preview.
  final String? turnId;

  /// Read-only display grouping key from the history entry's
  /// `user_turn_id` (GPT review, option 1): the user footer's lineage id,
  /// kept strictly separate from the canonical [turnId]. It is consumed
  /// only by turn-group ordering so an unanswered turn (no assistant
  /// footer, hence no canonical turn_id) can still group with its tool
  /// rows; it must never be used as a server identity by reconciliation,
  /// deletion, or any other control path.
  final String? userTurnId;

  /// Session-scoped chat/upload correlator; retries must reuse this value.
  final String? requestId;

  /// Canonical media refs from history; never a local disk path.
  final List<ChatMediaRef> mediaRefs;
  // Character-sent file cards (metadata only; bytes fetched on demand).
  final List<ChatArtifact> artifacts;

  /// In-memory local content not yet represented by a server history row.
  final bool retainOnRefresh;

  /// 用于「回复」引用(reply_to.ts);历史消息没有真实 epoch,退化为加载时刻——
  /// 只影响后端相对时间前缀的措辞("今天"而非准确日期),不影响功能正确性。
  final DateTime timestamp;

  /// 保留同一 id（key 稳定），仅关闭 animate；用于 reveal 完成后落定消息。
  ChatMessage settled() => ChatMessage(
    id: id,
    role: role,
    text: text,
    displayText: displayText,
    time: time,
    sticker: sticker,
    segments: segments,
    timestamp: timestamp,
    dateKey: dateKey,
    quotedText: quotedText,
    quotedLabel: quotedLabel,
    retryReplyTo: retryReplyTo,
    unanswered: unanswered,
    failed: failed,
    uncertainSince: uncertainSince,
    attachments: attachments,
    uploadNote: uploadNote,
    toolActivity: toolActivity,
    task: task,
    taskUnavailable: taskUnavailable,
    turnId: turnId,
    userTurnId: userTurnId,
    requestId: requestId,
    mediaRefs: mediaRefs,
    artifacts: artifacts,
    retainOnRefresh: retainOnRefresh,
  );

  ChatMessage copyWith({
    String? displayText,
    String? turnId,
    String? userTurnId,
    String? requestId,
    bool? retainOnRefresh,
    bool? unanswered,
    bool? failed,
    DateTime? uncertainSince,
    bool clearUncertain = false,
    String? time,
    String? quotedText,
    String? quotedLabel,
  }) => ChatMessage(
    id: id,
    role: role,
    text: text,
    displayText: displayText ?? this.displayText,
    time: time ?? this.time,
    sticker: sticker,
    animate: animate,
    segments: segments,
    timestamp: timestamp,
    dateKey: dateKey,
    quotedText: quotedText ?? this.quotedText,
    quotedLabel: quotedLabel ?? this.quotedLabel,
    retryReplyTo: retryReplyTo,
    unanswered: unanswered ?? this.unanswered,
    failed: failed ?? this.failed,
    uncertainSince: clearUncertain
        ? null
        : (uncertainSince ?? this.uncertainSince),
    attachments: attachments,
    uploadNote: uploadNote,
    toolActivity: toolActivity,
    task: task,
    taskUnavailable: taskUnavailable,
    turnId: turnId ?? this.turnId,
    userTurnId: userTurnId ?? this.userTurnId,
    requestId: requestId ?? this.requestId,
    mediaRefs: mediaRefs,
    artifacts: artifacts,
    retainOnRefresh: retainOnRefresh ?? this.retainOnRefresh,
  );
}

/// 聊天气泡「回复」引用目标,对齐后端 Brief 98 §2 的 reply_to 契约。
class ReplyTarget {
  const ReplyTarget({
    required this.text,
    required this.timestamp,
    this.messageId,
    this.focusText,
    this.segmentIndex,
  });

  factory ReplyTarget.fromMessage(
    ChatMessage message, {
    Iterable<ChatMessage>? messages,
  }) {
    final siblings = message.turnId == null
        ? [message]
        : (messages ?? [message])
              .where(
                (item) =>
                    item.turnId == message.turnId &&
                    item.role == message.role &&
                    item.text.trim().isNotEmpty,
              )
              .toList();
    final index = siblings.indexWhere((item) => item.id == message.id);
    return ReplyTarget(
      text: message.text,
      timestamp: siblings.isEmpty
          ? message.timestamp
          : siblings.first.timestamp,
      messageId:
          message.turnId != null &&
              (message.role == 'you' || message.role == 'him')
          ? '${message.turnId}:${message.role == 'you' ? 'user' : 'assistant'}'
          : null,
      focusText: message.text.trim().isEmpty ? null : message.text,
      segmentIndex: index < 0 ? null : index,
    );
  }

  final String text;
  final DateTime timestamp;
  final String? messageId;
  final String? focusText;
  final int? segmentIndex;
  static const _maxTextLength = 200;
  Map<String, dynamic> toJson() => {
    'text': text.length > _maxTextLength
        ? text.substring(0, _maxTextLength)
        : text,
    'ts': timestamp.millisecondsSinceEpoch / 1000,
    if (messageId != null) 'message_id': messageId,
    if (focusText != null)
      'focus_text': focusText!.length > _maxTextLength
          ? focusText!.substring(0, _maxTextLength)
          : focusText,
    if (segmentIndex != null && segmentIndex! >= 0)
      'segment_index': segmentIndex,
  };
}

/// 叙事分段：say/do/env/feel/narration，见 core/narrative_parser.py。
class NarrativeSegment {
  const NarrativeSegment({required this.type, required this.text});

  final String type;
  final String text;

  factory NarrativeSegment.fromJson(Map<String, dynamic> json) {
    return NarrativeSegment(
      type: (json['type'] ?? 'narration').toString(),
      text: (json['text'] ?? '').toString(),
    );
  }
}

class AttachmentPlaceholder {
  const AttachmentPlaceholder({
    required this.filename,
    required this.note,
    required this.kind,
  });

  final String filename;
  final String note;
  final String kind;

  bool get isImage =>
      kind == 'image' ||
      filename.startsWith('data:image/') ||
      _looksLikeImage(filename);

  static AttachmentPlaceholder? parse(String text) {
    final normalized = text.trim().replaceAll('\r\n', '\n');
    if (normalized.startsWith('data:image/')) {
      return AttachmentPlaceholder(
        filename: normalized,
        note: '',
        kind: 'image',
      );
    }
    final match = RegExp(
      '^📎\\s*(.+?)(?:\\n([\\s\\S]*))?\$',
    ).firstMatch(normalized);
    if (match != null) {
      return AttachmentPlaceholder(
        filename: match.group(1)?.trim().isEmpty ?? true
            ? '附件'
            : match.group(1)!.trim(),
        note: (match.group(2) ?? '').trim(),
        kind: _looksLikeImage(match.group(1) ?? '') ? 'image' : 'file',
      );
    }

    final legacy = RegExp(
      r'^[（(]?\s*上传了(?:(\d+)张)?(文件|图片)\s*[：:]\s*(.+?)[）)]?(?:\n([\s\S]*))?$',
    ).firstMatch(normalized);
    if (legacy != null) {
      final kindLabel = legacy.group(2) ?? '';
      final rawName = (legacy.group(3) ?? '').trim();
      return AttachmentPlaceholder(
        filename: rawName.isEmpty ? '附件' : rawName,
        note: (legacy.group(4) ?? '').trim(),
        kind: kindLabel == '图片' ? 'image' : 'file',
      );
    }

    final contextual = RegExp(
      r'^[（(]?\s*你发来了一个(文件|图片)\s*[：:]\s*([^,，）)]+)\s*(?:[,，]\s*内容如下)?[）)]?(?:[,，][\s\S]*)?$',
    ).firstMatch(normalized);
    if (contextual != null) {
      final kindLabel = contextual.group(1) ?? '';
      final rawName = (contextual.group(2) ?? '').trim();
      return AttachmentPlaceholder(
        filename: rawName.isEmpty ? '附件' : rawName,
        note: '',
        kind: kindLabel == '图片' ? 'image' : 'file',
      );
    }

    return null;
  }

  static bool _looksLikeImage(String name) {
    final lower = name.toLowerCase();
    return [
      '.jpg',
      '.jpeg',
      '.png',
      '.gif',
      '.webp',
      '.heic',
      '.heif',
      '.bmp',
    ].any(lower.contains);
  }
}

class ChatMediaRef {
  const ChatMediaRef({
    required this.kind,
    required this.filename,
    this.sha256,
    this.availability,
  });

  factory ChatMediaRef.fromJson(Map<String, dynamic> json) {
    return ChatMediaRef(
      kind: (json['kind'] ?? '').toString(),
      filename: (json['filename'] ?? '').toString(),
      sha256: _optionalMediaId(json['sha256']),
      availability: _optionalMediaId(json['availability']),
    );
  }

  static String? _optionalMediaId(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  final String kind;
  final String filename;
  final String? sha256;
  final String? availability;

  bool get isImage => kind == 'image';
}

class ChatLogEntry {
  const ChatLogEntry({
    this.legacyUserOnly = false,
    this.timestamp,
    this.userTimestamp,
    this.entryKind = '',
    this.toolActivity,
    this.turnId,
    this.userTurnId,
    this.requestId,
    this.assistantDisplayText,
    this.replyTo,
    this.mediaRefs = const [],
    this.artifacts = const [],
    required this.time,
    required this.user,
    required this.assistant,
  });

  factory ChatLogEntry.fromJson(Map<String, dynamic> json) {
    final rawRefs = json['media_refs'];
    // Phase B grouping: a tool_activity entry may carry its turn/request
    // correlator only inside the activity payload (standalone activity rows
    // have no top-level turn). Hoist it so ordering and reconciliation can
    // group the activity with its turn instead of treating it as unowned.
    final toolJson = json['tool_activity'];
    String? toolField(String key) =>
        toolJson is Map &&
            toolJson[key] is String &&
            (toolJson[key] as String).isNotEmpty
        ? toolJson[key] as String
        : null;
    final rawUser = (json['user'] ?? '').toString();
    final assistant = historyVisibleText((json['assistant'] ?? '').toString());
    return ChatLogEntry(
      // Old servers emit orphan writer blocks without a correlator. Preserve
      // that evidence before display cleanup removes the terminal footer.
      // This is a view projection, never a claim about remote execution.
      legacyUserOnly:
          assistant.trim().isEmpty &&
          (json['request_id'] ?? '').toString().isEmpty &&
          (json['turn_id'] ?? '').toString().isEmpty &&
          json['tool_activity'] == null &&
          (rawRefs is! List || rawRefs.isEmpty) &&
          ChatArtifact.parseList(json['artifacts']).isEmpty &&
          RegExp(
            r'(?:^|\r?\n)[ \t]*\\?>[ \t]*speaker:user(?:[ \t]+(?:turn_id|emotion|intensity|trigger|source|modality|asr_low):\S+)*[ \t]*$',
          ).hasMatch(rawUser.trimRight()),
      timestamp: json['ts'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              ((json['ts'] as num) * 1000).round(),
            )
          : null,
      userTimestamp: json['user_ts'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              ((json['user_ts'] as num) * 1000).round(),
            )
          : null,
      entryKind: (json['entry_kind'] ?? '').toString(),
      toolActivity: ToolActivity.tryParse(json['tool_activity']),
      turnId:
          json['turn_id'] is String && (json['turn_id'] as String).isNotEmpty
          ? json['turn_id'] as String
          : toolField('turn_id'),
      // GPT review (option 1): `user_turn_id` stays an independent field,
      // never promoted into the canonical turnId above. The backend only
      // emits it at the entry top level (from the user footer); it is a
      // display grouping key for unanswered turns, nothing more.
      userTurnId:
          json['user_turn_id'] is String &&
              (json['user_turn_id'] as String).isNotEmpty
          ? json['user_turn_id'] as String
          : null,
      requestId:
          json['request_id'] is String &&
              (json['request_id'] as String).isNotEmpty
          ? json['request_id'] as String
          : toolField('request_id'),
      assistantDisplayText: json['assistant_display_text'] is String
          ? historyVisibleText(json['assistant_display_text'] as String)
          : null,
      // Structured reply_to sidecar (reply-context boundary, step 1):
      // when present, `user` above is already the backend-projected clean
      // body and history display takes the quote from this sidecar
      // instead of regex-stripping envelopes out of the body.
      replyTo: HistoryReplyTo.tryParse(json['reply_to']),
      mediaRefs: rawRefs is List
          ? rawRefs
                .whereType<Map>()
                .map(
                  (item) =>
                      ChatMediaRef.fromJson(Map<String, dynamic>.from(item)),
                )
                .where(
                  (item) => item.filename.isNotEmpty || item.sha256 != null,
                )
                .toList(growable: false)
          : const [],
      artifacts: ChatArtifact.parseList(json['artifacts']),
      time: (json['time'] ?? '').toString(),
      user: historyVisibleText(rawUser),
      assistant: assistant,
    );
  }

  final String? turnId;

  /// User footer's lineage id (`user_turn_id`), when the backend extracted
  /// one. Independent of [turnId] by contract (2026-09-11 backend rule:
  /// only the terminal assistant footer sets the canonical turn id);
  /// consumed read-only by display turn grouping.
  final String? userTurnId;
  final String? requestId;
  final String? assistantDisplayText;

  /// Backend-projected structured quote for this entry's user row, or
  /// null for payloads that predate the sidecar (display then falls back
  /// to legacy envelope recovery on [user]).
  final HistoryReplyTo? replyTo;
  final List<ChatMediaRef> mediaRefs;
  final List<ChatArtifact> artifacts;
  final bool legacyUserOnly;
  final String entryKind;
  final DateTime? timestamp;
  final DateTime? userTimestamp;
  final ToolActivity? toolActivity;
  final String time;
  final String user;
  final String assistant;
}

class ChatLogDay {
  const ChatLogDay({
    required this.date,
    required this.entries,
    required this.rawFallback,
  });

  factory ChatLogDay.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'];
    return ChatLogDay(
      date: (json['date'] ?? '').toString(),
      entries: rawEntries is List
          ? rawEntries
                .whereType<Map>()
                .map(
                  (entry) =>
                      ChatLogEntry.fromJson(Map<String, dynamic>.from(entry)),
                )
                .toList(growable: false)
          : const [],
      rawFallback: json['raw_fallback'] == true,
    );
  }

  final String date;
  final List<ChatLogEntry> entries;
  final bool rawFallback;
}

class ChatLogDates {
  const ChatLogDates({required this.dates, required this.count});

  factory ChatLogDates.fromJson(Map<String, dynamic> json) {
    final rawDates = json['dates'];
    return ChatLogDates(
      dates: rawDates is List
          ? rawDates.map((date) => date.toString()).toList(growable: false)
          : const [],
      count: json['count'] is num
          ? (json['count'] as num).toInt()
          : int.tryParse((json['count'] ?? '0').toString()) ?? 0,
    );
  }

  final List<String> dates;
  final int count;
}

/// Mobile channel 的自包含表情包 payload；图片字节只在 UI 层按需解码。
class StickerPayload {
  const StickerPayload({required this.emotion, required this.dataUrl});

  static StickerPayload? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    if (json['kind']?.toString() != 'sticker') return null;
    final dataUrl = json['data_url']?.toString().trim() ?? '';
    if (dataUrl.isEmpty) return null;
    return StickerPayload(
      emotion: json['emotion']?.toString() ?? '',
      dataUrl: dataUrl,
    );
  }

  final String emotion;
  final String dataUrl;

  Map<String, dynamic> toJson() => {
    'kind': 'sticker',
    'emotion': emotion,
    'data_url': dataUrl,
  };
}
