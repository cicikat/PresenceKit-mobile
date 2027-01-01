// Domain model split from app_models.dart (Phase 2). Class bodies are
// verbatim; only the private top-level helpers were renamed to internal
// names in model_helpers.dart so sibling model files can share them.

import 'chat_models.dart';
import 'model_helpers.dart';

export 'dream_catalog.dart';

class DreamSceneStatusItem {
  const DreamSceneStatusItem({required this.label, required this.value});
  final String label;
  final String value;

  factory DreamSceneStatusItem.fromJson(Map<String, dynamic> json) =>
      DreamSceneStatusItem(
        label: json['label']?.toString() ?? '',
        value: json['value']?.toString() ?? '',
      );
}

class DreamSceneChoice {
  const DreamSceneChoice({
    required this.id,
    required this.action,
    required this.label,
    this.text = '',
  });

  final String id;
  final String action;
  final String label;
  final String text;

  factory DreamSceneChoice.fromJson(Map<String, dynamic> json) =>
      DreamSceneChoice(
        id: json['id']?.toString() ?? '',
        action: json['action']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
      );
}

class DreamSceneCard {
  const DreamSceneCard({
    this.turn = 0,
    this.chapter = '',
    this.location = '',
    this.time = '',
    this.timeline = '',
    this.dreamId,
    this.token,
    this.canSave = false,
    this.status = const [],
    this.choices = const [],
  });

  final int turn;
  final String chapter;
  final String location;
  final String time;
  final String timeline;
  final String? dreamId;
  final String? token;
  final bool canSave;
  final List<DreamSceneStatusItem> status;
  final List<DreamSceneChoice> choices;

  bool get hasVisibleInfo =>
      chapter.isNotEmpty ||
      location.isNotEmpty ||
      time.isNotEmpty ||
      status.isNotEmpty ||
      choices.isNotEmpty ||
      canSave;

  bool get canSubmit =>
      dreamId != null &&
      dreamId!.isNotEmpty &&
      token != null &&
      token!.isNotEmpty;

  static DreamSceneCard? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    if (json.isEmpty) return null;
    final rawStatus = json['status'];
    final rawChoices = json['choices'];
    final rawDreamId = json['dream_id']?.toString().trim();
    final rawToken = json['token']?.toString().trim();
    final card = DreamSceneCard(
      turn: json['turn'] is int
          ? json['turn'] as int
          : int.tryParse(json['turn']?.toString() ?? '') ?? 0,
      chapter: json['chapter']?.toString().trim() ?? '',
      location: json['location']?.toString().trim() ?? '',
      time: json['time']?.toString().trim() ?? '',
      timeline: json['timeline']?.toString().trim() ?? '',
      dreamId: (rawDreamId == null || rawDreamId.isEmpty) ? null : rawDreamId,
      token: (rawToken == null || rawToken.isEmpty) ? null : rawToken,
      canSave: json['can_save'] == true,
      status: rawStatus is List
          ? rawStatus
                .whereType<Map>()
                .map(
                  (e) => DreamSceneStatusItem.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .where((e) => e.label.isNotEmpty)
                .toList(growable: false)
          : const [],
      choices: rawChoices is List
          ? rawChoices
                .whereType<Map>()
                .map(
                  (e) =>
                      DreamSceneChoice.fromJson(Map<String, dynamic>.from(e)),
                )
                .where((e) => e.id.isNotEmpty && e.label.isNotEmpty)
                .toList(growable: false)
          : const [],
    );
    return card.hasVisibleInfo ? card : null;
  }
}

class DreamScenarioPace {
  const DreamScenarioPace({
    required this.mode,
    required this.paused,
    required this.version,
  });

  final String mode;
  final bool paused;
  final int version;

  static DreamScenarioPace? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final mode = json['mode']?.toString().trim() ?? '';
    final version = json['version'];
    if (mode.isEmpty || version is! int || json['paused'] is! bool) {
      return null;
    }
    return DreamScenarioPace(
      mode: mode,
      paused: json['paused'] as bool,
      version: version,
    );
  }
}

class DreamScenarioProgress {
  const DreamScenarioProgress({
    this.scriptId,
    this.stageTurns = 0,
    this.endingState,
    this.pace,
  });

  final String? scriptId;
  final int stageTurns;
  final String? endingState;
  final DreamScenarioPace? pace;

  bool get completed => endingState == 'completed';

  static DreamScenarioProgress? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final graph = json['graph'] is Map
        ? Map<String, dynamic>.from(json['graph'] as Map)
        : const <String, dynamic>{};
    final rawScriptId = json['script_id']?.toString().trim();
    final rawEnding = json['ending_state']?.toString().trim();
    return DreamScenarioProgress(
      scriptId: (rawScriptId == null || rawScriptId.isEmpty)
          ? null
          : rawScriptId,
      stageTurns: modelActInt(json['stage_turns']),
      endingState: (rawEnding == null || rawEnding.isEmpty) ? null : rawEnding,
      pace: DreamScenarioPace.tryParse(graph['pace']),
    );
  }
}

class DreamGallerySummary {
  const DreamGallerySummary({
    required this.scriptId,
    required this.unlockedEndings,
    this.read = false,
  });

  final String scriptId;
  final int unlockedEndings;
  final bool read;

  static List<DreamGallerySummary> parseAll(Object? raw) {
    if (raw is! Map) return const [];
    final items = <DreamGallerySummary>[];
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final endings = value['endings'];
      items.add(
        DreamGallerySummary(
          scriptId: entry.key.toString(),
          unlockedEndings: endings is List ? endings.length : 0,
          read: value['read'] == true,
        ),
      );
    }
    return items;
  }
}

// State sync and older servers send display text without the live segments.
// Only interpret the four narrative markers, never user text or arbitrary HTML.
final _dreamTag = RegExp(r'<(/?)(say|do|env|feel)>', caseSensitive: false);
final _dreamInline = RegExp(r'</?(?:hl|sm|big)>', caseSensitive: false);
String dreamPlainText(String text) => text.replaceAll(_dreamInline, '');
List<NarrativeSegment> dreamNarrative(String text) {
  text = dreamPlainText(text);
  final result = <NarrativeSegment>[];
  void add(String type, String body) {
    if (body.trim().isNotEmpty) {
      result.add(NarrativeSegment(type: type, text: body.trim()));
    }
  }

  var start = 0;
  String? type;
  for (final tag in _dreamTag.allMatches(text)) {
    add(type ?? 'narration', text.substring(start, tag.start));
    type = tag[1] == '/' ? null : tag[2]!.toLowerCase();
    start = tag.end;
  }
  if (start != 0) {
    add(type ?? 'narration', text.substring(start));
    return result;
  }
  final speech = <String>[];
  void flush() {
    add('say', speech.join('\n'));
    speech.clear();
  }

  final marker = RegExp(r'^(?:\*([^*]+)\*|_([^_]+)_|>\s*(.+))$');
  for (final line in text.split('\n')) {
    final match = marker.firstMatch(line.trim());
    if (match != null) {
      flush();
      add(
        match[1] != null
            ? 'do'
            : match[2] != null
            ? 'feel'
            : 'env',
        match[1] ?? match[2] ?? match[3]!,
      );
    } else if (line.trim().isEmpty) {
      flush();
    } else {
      speech.add(line);
    }
  }
  flush();
  return result;
}

String dreamReadingText(String text) => _dreamTag.hasMatch(text)
    ? dreamNarrative(text).map((part) => part.text).join('\n')
    : dreamPlainText(text);

/// A bounded, already-rendered tail. Never replay actions or import metadata.
class DreamHandoff {
  const DreamHandoff._(this.revision, this.messages);

  final int revision;
  final List<ChatMessage> messages;

  static DreamHandoff? parse(Object? value) {
    if (value is! Map || value['version'] != 1 || value['version'] is! int) {
      return null;
    }
    final revision = value['revision'];
    final rows = value['messages'];
    if (revision is! int ||
        revision < 0 ||
        rows is! List ||
        rows.length > 12 ||
        (rows.length.isOdd &&
            (rows.first is! Map || rows.first['opening'] != true))) {
      return null;
    }
    final messages = <ChatMessage>[];
    var remaining = 6000;
    for (final row in rows) {
      final user = (messages.length + rows.length).isEven;
      if (row is! Map || row['role'] != (user ? 'user' : 'assistant')) {
        return null;
      }
      final text = row['content'];
      if (text is! String || text.isEmpty || text.length > 2 * remaining) {
        return null;
      }
      remaining -= text.runes.length;
      if (remaining < 0) return null;
      messages.add(
        ChatMessage(
          role: user ? 'you' : 'him',
          text: text,
          time: '',
          segments: user ? null : dreamNarrative(text),
        ),
      );
    }
    return DreamHandoff._(revision, List.unmodifiable(messages));
  }
}

class DreamState {
  final String? openingStatus;
  final Map<String, dynamic>? suggestion;
  final List<Map<String, dynamic>> sessionFields;
  final Map<String, dynamic>? sessionSpec;
  const DreamState({
    this.suggestion,
    this.openingStatus,
    this.sessionFields = const [],
    this.sessionSpec,
    this.handoff,
    this.handoffOffered = false,
    required this.status,
    required this.sceneLabel,
    required this.emotionLabel,
    required this.dreamStability,
    required this.dreamDepth,
    this.dreamMode = 'sandbox',
    this.dreamId,
    this.scriptId,
    this.sceneCard,
    this.scenario,
    this.galleries = const [],
    this.symbolicAnchors = const [],
  });

  final DreamHandoff? handoff;
  final bool handoffOffered;
  final String status;
  final String sceneLabel;
  final String emotionLabel;
  final int? dreamStability;
  final int? dreamDepth;
  final String dreamMode;
  final String? dreamId;
  final String? scriptId;
  final DreamSceneCard? sceneCard;
  final DreamScenarioProgress? scenario;
  final List<DreamGallerySummary> galleries;
  final List<String> symbolicAnchors;

  bool get isActive =>
      status == 'DREAM_ACTIVE' || status == 'DREAM_EXIT_REQUESTED';

  DreamState copyWith({
    DreamSceneCard? sceneCard,
    bool clearSceneCard = false,
    DreamScenarioProgress? scenario,
  }) => DreamState(
    suggestion: suggestion,
    openingStatus: openingStatus,
    sessionFields: sessionFields,
    sessionSpec: sessionSpec,
    handoff: handoff,
    handoffOffered: handoffOffered,
    status: status,
    sceneLabel: sceneLabel,
    emotionLabel: emotionLabel,
    dreamStability: dreamStability,
    dreamDepth: dreamDepth,
    dreamMode: dreamMode,
    dreamId: dreamId,
    scriptId: scriptId,
    sceneCard: clearSceneCard ? null : (sceneCard ?? this.sceneCard),
    scenario: scenario ?? this.scenario,
    galleries: galleries,
    symbolicAnchors: symbolicAnchors,
  );

  factory DreamState.fromJson(Map<String, dynamic> json) {
    int? number(Object? value) {
      if (value is num) return value.round();
      return int.tryParse(value?.toString() ?? '');
    }

    final scenario = DreamScenarioProgress.tryParse(json['scenario']);
    final rawMode = json['dream_mode']?.toString().trim();
    final rawDreamId = json['dream_id']?.toString().trim();
    final rawAnchors = json['symbolic_anchors'];
    final anchors = rawAnchors is List
        ? rawAnchors
              .map(
                (item) => item is Map
                    ? item['label']?.toString() ?? ''
                    : item.toString(),
              )
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .take(6)
              .toList(growable: false)
        : const <String>[];
    return DreamState(
      suggestion: json['suggestion'] as Map<String, dynamic>?,
      openingStatus: json['opening_status'] as String?,
      sessionFields: (json['session_fields'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(),
      sessionSpec: json['session_spec'] as Map<String, dynamic>?,
      handoffOffered: json.containsKey('handoff'),
      handoff:
          json['status'] == 'DREAM_ACTIVE' &&
              rawDreamId != null &&
              rawDreamId.isNotEmpty &&
              const {'sandbox', 'scenario', 'mirror'}.contains(rawMode)
          ? DreamHandoff.parse(json['handoff'])
          : null,
      status: json['status']?.toString() ?? 'REALITY_CHAT',
      sceneLabel:
          json['scene_label']?.toString() ??
          json['scene_state']?.toString() ??
          '梦境边缘',
      emotionLabel: json['emotion_label']?.toString() ?? '未命名',
      dreamStability: number(json['dream_stability']),
      dreamDepth: number(json['dream_depth']),
      dreamMode: (rawMode == null || rawMode.isEmpty) ? 'sandbox' : rawMode,
      dreamId: (rawDreamId == null || rawDreamId.isEmpty) ? null : rawDreamId,
      scriptId: scenario?.scriptId,
      sceneCard: DreamSceneCard.tryParse(json['scene_card']),
      scenario: scenario,
      galleries: DreamGallerySummary.parseAll(json['galleries']),
      symbolicAnchors: anchors,
    );
  }
}

class DreamChatResponse {
  const DreamChatResponse({
    required this.reply,
    required this.exitAccepted,
    required this.forceExited,
    required this.error,
    this.segments = const [],
    this.segmentedContent,
    this.sceneCard,
    this.msgId,
    this.dreamId,
    this.saved = false,
  });

  final String reply;
  final bool exitAccepted;
  final bool forceExited;
  final String? error;
  final List<NarrativeSegment> segments;
  final String? segmentedContent;
  final DreamSceneCard? sceneCard;
  final String? msgId;
  final String? dreamId;
  final bool saved;

  factory DreamChatResponse.fromJson(Map<String, dynamic> json) {
    final rawSegments = json['segments'];
    return DreamChatResponse(
      reply: json['reply']?.toString() ?? '',
      exitAccepted: json['exit_accepted'] == true,
      forceExited: json['force_exited'] == true,
      error: json['error']?.toString(),
      segments: rawSegments is List
          ? [
              for (final entry in rawSegments)
                if (entry is Map)
                  NarrativeSegment.fromJson(Map<String, dynamic>.from(entry)),
            ]
          : const [],
      segmentedContent: json['segmented_content']?.toString(),
      sceneCard: DreamSceneCard.tryParse(json['scene_card']),
      msgId: json['msg_id']?.toString(),
      dreamId: json['dream_id']?.toString(),
      saved: json['saved'] == true,
    );
  }
}

class PromptAssetOption {
  const PromptAssetOption({required this.id, required this.label});

  final String id;
  final String label;

  factory PromptAssetOption.fromJson(Object? value) {
    if (value is String) return PromptAssetOption(id: value, label: value);
    final json = value is Map ? Map<String, dynamic>.from(value) : const {};
    final id = json['id']?.toString() ?? '';
    return PromptAssetOption(id: id, label: json['label']?.toString() ?? id);
  }
}

class PromptAssets {
  const PromptAssets({required this.characters, required this.activeCharacter});

  final List<PromptAssetOption> characters;
  final String activeCharacter;

  factory PromptAssets.fromJson(Map<String, dynamic> json) {
    List<PromptAssetOption> options(Object? value) => value is List
        ? value
              .map(PromptAssetOption.fromJson)
              .where((item) => item.id.isNotEmpty)
              .toList(growable: false)
        : const [];
    final active = json['active'] is Map
        ? Map<String, dynamic>.from(json['active'] as Map)
        : const <String, dynamic>{};
    return PromptAssets(
      characters: options(json['characters']),
      activeCharacter: active['active_character']?.toString() ?? '',
    );
  }
}

/// 与 desktop EntryManager 对齐的世界书条目：desktop 用 `keyword` 关键词组作为
/// 展示名(而非独立的 label 字段),`enabled` 是条目自身的勾选状态。
class LoreEntry {
  const LoreEntry({
    required this.id,
    required this.keyword,
    required this.content,
    required this.enabled,
    required this.regex,
    required this.insertionOrder,
  });

  factory LoreEntry.fromJson(Map<String, dynamic> json) {
    final keywordRaw = json['keyword'];
    return LoreEntry(
      id: json['id']?.toString() ?? '',
      keyword: keywordRaw is List
          ? keywordRaw.map((item) => item.toString()).toList(growable: false)
          : const [],
      content: json['content']?.toString() ?? '',
      enabled: json['enabled'] != false,
      regex: json['regex'] == true,
      insertionOrder: (json['insertion_order'] as num?)?.toInt() ?? 100,
    );
  }

  final String id;
  final List<String> keyword;
  final String content;
  final bool enabled;
  final bool regex;
  final int insertionOrder;

  String get displayLabel => keyword.isNotEmpty ? keyword.join(', ') : id;

  Map<String, dynamic> toJson({bool? enabled}) => {
    'keyword': keyword,
    'content': content,
    'enabled': enabled ?? this.enabled,
    'regex': regex,
    'insertion_order': insertionOrder,
  };
}

/// 与 desktop EntryManager 对齐的破限条目：`title` 是展示名,`enabled` 是条目
/// 自身的勾选状态(不是 /settings/prompt-assets 那套聚合 enabled_jailbreaks)。
class JailbreakEntry {
  const JailbreakEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.enabled,
    required this.layer,
  });

  factory JailbreakEntry.fromJson(Map<String, dynamic> json) {
    return JailbreakEntry(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      enabled: json['enabled'] != false,
      layer: (json['layer'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String title;
  final String content;
  final bool enabled;
  final int layer;

  String get displayLabel => title.isNotEmpty ? title : id;

  Map<String, dynamic> toJson({bool? enabled}) => {
    'title': title,
    'content': content,
    'enabled': enabled ?? this.enabled,
    'layer': layer,
  };
}

class DreamSettings {
  final String? editorId;
  final String? etag;
  const DreamSettings({
    this.editorId,
    this.etag,
    required this.enableDreamLorebook,
    required this.worldLayer,
    required this.jailbreakPreset,
    List<String>? jailbreakPresets,
    this.memoryAccess = 'relationship_summary',
    this.boundaryLevel = 'body_perceptible',
    this.lucidMode = 'lucid_shared',
  }) : _jailbreakPresets = jailbreakPresets;

  final bool enableDreamLorebook;
  final String worldLayer;
  final String memoryAccess;
  final String boundaryLevel;
  final String lucidMode;
  final String jailbreakPreset;
  final List<String>? _jailbreakPresets;
  List<String> get jailbreakPresets => _jailbreakPresets ?? [jailbreakPreset];

  factory DreamSettings.fromJson(Map<String, dynamic> json) {
    return DreamSettings(
      editorId: json['char_id'] as String?,
      etag: json['etag'] as String?,
      memoryAccess: json['memory_access']?.toString() ?? 'relationship_summary',
      boundaryLevel: json['boundary_level']?.toString() ?? 'body_perceptible',
      lucidMode: json['lucid_mode']?.toString() ?? 'lucid_shared',
      enableDreamLorebook: json['enable_dream_lorebook'] != false,
      worldLayer: json['world_layer']?.toString() ?? 'reality_derived',
      jailbreakPreset: json['jailbreak_preset']?.toString() ?? 'default',
      jailbreakPresets: json['jailbreak_presets'] is List
          ? (json['jailbreak_presets'] as List).whereType<String>().toList()
          : null,
    );
  }
}

class DreamStats {
  const DreamStats({
    required this.totalValid,
    required this.totalArchived,
    required this.lastDreamAt,
  });

  factory DreamStats.fromJson(Map<String, dynamic> json) {
    final lastAt = json['last_dream_at'];
    return DreamStats(
      totalValid: modelActInt(json['total_valid']),
      totalArchived: modelActInt(json['total_archived']),
      lastDreamAt: lastAt is num ? lastAt.toDouble() : null,
    );
  }

  final int totalValid;
  final int totalArchived;
  final double? lastDreamAt;
}

class DreamWakeResult {
  const DreamWakeResult({
    required this.retained,
    required this.exited,
    this.retentionText,
    this.closedNow = false,
    this.alreadyClosed = false,
    this.archiveOk,
  });

  factory DreamWakeResult.fromJson(Map<String, dynamic> json) {
    return DreamWakeResult(
      retained: json['retained'] == true,
      exited: json['exited'] == true,
      retentionText: json['retention_text']?.toString(),
      closedNow: json['closed_now'] == true,
      alreadyClosed: json['already_closed'] == true,
      archiveOk: json['archive_ok'] as bool?,
    );
  }

  final bool retained;
  final bool exited;
  final String? retentionText;
  final bool closedNow;
  final bool alreadyClosed;
  final bool? archiveOk;
  bool get confirmedClosed =>
      !retained && (closedNow || (alreadyClosed && archiveOk != false));
}
