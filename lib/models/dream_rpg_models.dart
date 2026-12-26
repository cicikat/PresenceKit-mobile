/// Data models for the two-lane RPG Dream protocol.
///
/// Dice roll IDs, seeds, DCs, KP prompts, and hidden facts are never surfaced
/// in player UI. Unknown entry kinds degrade to plain text rendering.
class RpgErrorCodes {
  static const String endpointRequired = 'RPG_ENDPOINT_REQUIRED';
  static const String notActive = 'RPG_NOT_ACTIVE';
  static const String dreamIdMismatch = 'RPG_DREAM_ID_MISMATCH';
  static const String roundBusy = 'RPG_ROUND_BUSY';
  static const String idempotencyConflict = 'RPG_IDEMPOTENCY_CONFLICT';
  static const String revisionConflict = 'RPG_REVISION_CONFLICT';
  static const String invalidLane = 'RPG_INVALID_LANE';
  static const String kpOutputInvalid = 'RPG_KP_OUTPUT_INVALID';
  static const String kpTimeout = 'RPG_KP_TIMEOUT';
  static const String kpUnavailable = 'RPG_KP_UNAVAILABLE';
  static const String characterGenerationFailed =
      'RPG_CHARACTER_GENERATION_FAILED';
  static const String sessionUncertain = 'RPG_SESSION_UNCERTAIN';
}

class RpgSessionState {
  const RpgSessionState({
    required this.dreamId,
    required this.charId,
    this.scriptId,
    required this.status,
    required this.roundStatus,
    this.activeRoundId,
    this.activeBranchId,
    this.sceneRevision = 0,
    this.lastErrorCode,
    this.sessionHealth = 'ok',
  });

  final String dreamId;
  final String charId;
  final String? scriptId;
  final String status;
  final String roundStatus;
  final String? activeRoundId;
  final String? activeBranchId;
  final int sceneRevision;
  final String? lastErrorCode;
  final String sessionHealth;

  bool get isReadOnly =>
      sessionHealth != 'ok' ||
      roundStatus == 'uncertain' ||
      status == 'uncertain' ||
      status == 'closed' ||
      lastErrorCode == RpgErrorCodes.sessionUncertain;

  RpgSessionState updated({
    required int revision,
    String? branch,
    String? round,
    String? roundStatus,
  }) => RpgSessionState(
    dreamId: dreamId,
    charId: charId,
    scriptId: scriptId,
    status: status,
    roundStatus: roundStatus ?? this.roundStatus,
    activeRoundId: round ?? activeRoundId,
    activeBranchId: branch ?? activeBranchId,
    sceneRevision: revision,
    sessionHealth: sessionHealth,
  );

  factory RpgSessionState.fromJson(Map<String, dynamic> json) =>
      RpgSessionState(
        dreamId: json['dream_id']?.toString() ?? '',
        charId: json['char_id']?.toString() ?? '',
        scriptId: json['script_id']?.toString(),
        status: json['status']?.toString() ?? 'uncertain',
        roundStatus: json['round_status']?.toString() ?? 'unknown',
        activeRoundId: json['active_round_id']?.toString(),
        activeBranchId: json['active_branch_id']?.toString(),
        sceneRevision: json['scene_revision'] is int
            ? json['scene_revision'] as int
            : int.tryParse(json['scene_revision']?.toString() ?? '') ?? 0,
        lastErrorCode: json['last_error_code']?.toString(),
        sessionHealth: json['session_health']?.toString() ?? 'unknown',
      );
}

class RpgStateSnapshot {
  const RpgStateSnapshot({this.session, this.scene = const {}});

  final RpgSessionState? session;
  final Map<String, String> scene;

  factory RpgStateSnapshot.fromJson(Map<String, dynamic> json) {
    final rawSession = json['session'];
    final rawScene = json['scene'];
    final parsedScene = <String, String>{};
    if (rawScene is Map) {
      for (final entry in rawScene.entries) {
        final key = entry.key.toString().trim();
        final value = entry.value?.toString().trim() ?? '';
        if (key.isNotEmpty && value.isNotEmpty) {
          parsedScene[key] = value;
        }
      }
    }
    return RpgStateSnapshot(
      session: rawSession is Map
          ? RpgSessionState.fromJson(Map<String, dynamic>.from(rawSession))
          : null,
      scene: parsedScene,
    );
  }
}

class RpgEntry {
  const RpgEntry({
    required this.entryId,
    required this.lane,
    required this.kind,
    required this.content,
    required this.ts,
    required this.correlationId,
    this.revision,
    this.branchId,
  });

  final String entryId;
  final String lane;
  final String kind;
  final String content;
  final double ts;
  final String correlationId;
  final int? revision;
  final String? branchId;

  factory RpgEntry.fromJson(Map<String, dynamic> json) {
    final rawTs = json['ts'];
    final rawRev = json['revision'];
    return RpgEntry(
      entryId: json['entry_id']?.toString() ?? '',
      lane: json['lane']?.toString() ?? 'unknown',
      kind: json['kind']?.toString() ?? 'text',
      content: json['content']?.toString() ?? '',
      ts: rawTs is num ? rawTs.toDouble() : double.tryParse('$rawTs') ?? 0,
      correlationId: json['correlation_id']?.toString() ?? '',
      revision: rawRev is int ? rawRev : int.tryParse('${rawRev ?? ''}'),
      branchId: json['branch_id']?.toString(),
    );
  }
}

class RpgTranscriptPage {
  const RpgTranscriptPage({
    required this.items,
    this.nextBefore,
    this.hasMore = false,
    this.partialRead = false,
    this.sceneRevision = 0,
    this.activeBranchId = 'root',
  });

  final List<RpgEntry> items;
  final String? nextBefore;
  final bool hasMore;
  final bool partialRead;
  final int sceneRevision;
  final String activeBranchId;

  factory RpgTranscriptPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return RpgTranscriptPage(
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map((row) => RpgEntry.fromJson(Map<String, dynamic>.from(row)))
                .toList(growable: false)
          : const [],
      nextBefore: json['next_before']?.toString(),
      hasMore: json['has_more'] == true,
      partialRead: json['partial_read'] == true,
      sceneRevision: json['scene_revision'] is int
          ? json['scene_revision'] as int
          : int.tryParse('${json['scene_revision'] ?? ''}') ?? 0,
      activeBranchId: json['active_branch_id']?.toString() ?? 'root',
    );
  }
}

class RpgTurnResult {
  const RpgTurnResult({
    required this.dreamId,
    required this.roundId,
    required this.requestId,
    required this.status,
    required this.sceneRevision,
    this.entries = const [],
    this.characterReplyGenerated = false,
    this.error,
  });

  final String dreamId;
  final String roundId;
  final String requestId;
  final String status;
  final int sceneRevision;
  final List<RpgEntry> entries;
  final bool characterReplyGenerated;
  final String? error;

  factory RpgTurnResult.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'];
    return RpgTurnResult(
      dreamId: json['dream_id']?.toString() ?? '',
      roundId: json['round_id']?.toString() ?? '',
      requestId: json['request_id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'failed',
      sceneRevision: json['scene_revision'] is int
          ? json['scene_revision'] as int
          : int.tryParse('${json['scene_revision'] ?? ''}') ?? 0,
      entries: rawEntries is List
          ? rawEntries
                .whereType<Map>()
                .map((row) => RpgEntry.fromJson(Map<String, dynamic>.from(row)))
                .toList(growable: false)
          : const [],
      characterReplyGenerated: json['character_reply_generated'] == true,
      error: json['error']?.toString(),
    );
  }
}

class RpgCorrectionResult {
  const RpgCorrectionResult({
    required this.dreamId,
    required this.requestId,
    required this.operation,
    required this.sceneRevision,
    required this.activeBranchId,
    required this.idempotent,
    required this.entry,
  });

  final String dreamId;
  final String requestId;
  final String operation;
  final int sceneRevision;
  final String activeBranchId;
  final bool idempotent;
  final RpgEntry entry;

  factory RpgCorrectionResult.fromJson(Map<String, dynamic> json) =>
      RpgCorrectionResult(
        dreamId: json['dream_id']?.toString() ?? '',
        requestId: json['request_id']?.toString() ?? '',
        operation: json['operation']?.toString() ?? 'clarify',
        sceneRevision: json['scene_revision'] is int
            ? json['scene_revision'] as int
            : int.tryParse('${json['scene_revision'] ?? ''}') ?? 0,
        activeBranchId: json['active_branch_id']?.toString() ?? 'root',
        idempotent: json['idempotent'] == true,
        entry: RpgEntry.fromJson(
          json['entry'] is Map
              ? Map<String, dynamic>.from(json['entry'] as Map)
              : const <String, dynamic>{},
        ),
      );
}
