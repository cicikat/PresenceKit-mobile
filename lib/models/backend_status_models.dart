// Domain model split from app_models.dart (Phase 2). Class bodies are
// verbatim; only the private top-level helpers were renamed to internal
// names in model_helpers.dart so sibling model files can share them.

import '../l10n/l10n.dart';
import 'chat_artifact.dart';
import 'chat_delivery_receipt.dart';
import 'model_helpers.dart';

class BehaviorTestSpec {
  const BehaviorTestSpec({
    required this.kind,
    required this.delivery,
    required this.label,
    required this.content,
  });

  factory BehaviorTestSpec.forKind(String kind, AppLocalizations l10n) {
    return switch (kind) {
      'overlay_message' => BehaviorTestSpec(
        kind: 'overlay_message',
        delivery: 'overlay',
        label: l10n.overlayLabel,
        content: l10n.behaviorOverlayTestMessage,
      ),
      'lock_screen_confirm' => BehaviorTestSpec(
        kind: 'lock_screen_confirm',
        delivery: 'overlay',
        label: l10n.lockConfirmLabel,
        content: l10n.behaviorLockTestMessage,
      ),
      'takeout_overlay' => BehaviorTestSpec(
        kind: 'takeout_overlay',
        delivery: 'overlay',
        label: l10n.takeoutConfirmLabel,
        content: l10n.behaviorTakeoutTestMessage,
      ),
      _ => BehaviorTestSpec(
        kind: 'notify',
        delivery: 'notification',
        label: l10n.normalNotificationLabel,
        content: l10n.behaviorNotificationTestMessage,
      ),
    };
  }

  final String kind;
  final String delivery;
  final String label;
  final String content;
}

class BehaviorDecisionStatus {
  const BehaviorDecisionStatus({
    required this.ts,
    required this.stage,
    required this.sent,
    required this.reason,
    required this.candidatesCount,
    required this.score,
    required this.risk,
    required this.tier,
    required this.eventType,
    required this.narrative,
    required this.focusApp,
    required this.screenTextHint,
    required this.behaviorKind,
    required this.behaviorId,
    required this.delivery,
    required this.replyPreview,
  });

  factory BehaviorDecisionStatus.fromJson(Map<String, dynamic> json) {
    final picked = json['picked'] is Map
        ? Map<String, dynamic>.from(json['picked'] as Map)
        : const <String, dynamic>{};
    final behavior = json['behavior'] is Map
        ? Map<String, dynamic>.from(json['behavior'] as Map)
        : const <String, dynamic>{};
    return BehaviorDecisionStatus(
      ts: json['ts'] is num ? (json['ts'] as num).toDouble() : null,
      stage: (json['stage'] ?? 'unknown').toString(),
      sent: json['sent'] == true,
      reason: (json['reason'] ?? '').toString(),
      candidatesCount: json['candidates_count'] is num
          ? (json['candidates_count'] as num).toInt()
          : null,
      score: json['score'] is num ? (json['score'] as num).toInt() : null,
      risk: json['risk'] is num ? (json['risk'] as num).toInt() : null,
      tier: (json['tier'] ?? '').toString(),
      eventType: (picked['type'] ?? '').toString(),
      narrative: (picked['narrative'] ?? '').toString(),
      focusApp: (picked['focus_app'] ?? '').toString(),
      screenTextHint: (picked['screen_text_hint'] ?? '').toString(),
      behaviorKind: (behavior['level'] ?? behavior['kind'] ?? '').toString(),
      behaviorId: (behavior['behavior_id'] ?? '').toString(),
      delivery: (behavior['delivery'] ?? '').toString(),
      replyPreview: (json['reply_preview'] ?? '').toString(),
    );
  }

  final double? ts;
  final String stage;
  final bool sent;
  final String reason;
  final int? candidatesCount;
  final int? score;
  final int? risk;
  final String tier;
  final String eventType;
  final String narrative;
  final String focusApp;
  final String screenTextHint;
  final String behaviorKind;
  final String behaviorId;
  final String delivery;
  final String replyPreview;

  String get timeLabel {
    final value = ts;
    if (value == null) return '未运行';
    return modelFormatDateTime(
      DateTime.fromMillisecondsSinceEpoch((value * 1000).round()),
    );
  }
}

class BackendChatResponse {
  const BackendChatResponse({
    required this.reply,
    this.displayText,
    required this.emotion,
    this.msgId,
    this.turnId,
    this.artifacts = const [],
    this.criticalWritten,
    this.state,
    this.deliveryReceipt,
  });

  factory BackendChatResponse.fromJson(Map<String, dynamic> json) {
    String? toId(Object? raw) {
      final s = raw?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return BackendChatResponse(
      state: json['state'] as String?,
      reply: (json['reply'] ?? '').toString(),
      criticalWritten: json['critical_written'] is bool
          ? json['critical_written'] as bool
          : null,
      displayText: json['display_text'] is String
          ? json['display_text'] as String
          : null,
      emotion: (json['emotion'] ?? 'neutral').toString(),
      msgId: toId(json['msg_id']) ?? toId(json['turn_id']),
      turnId: toId(json['turn_id']),
      artifacts: ChatArtifact.parseList(json['artifacts']),
      deliveryReceipt: MobileDeliveryReceipt.fromFinalResponse(json),
    );
  }

  BackendChatResponse withoutDeliveryReceipt() => deliveryReceipt == null
      ? this
      : BackendChatResponse(
          reply: reply,
          displayText: displayText,
          emotion: emotion,
          msgId: msgId,
          turnId: turnId,
          artifacts: artifacts,
          criticalWritten: criticalWritten,
          state: state,
        );

  final MobileDeliveryReceipt? deliveryReceipt;
  final List<ChatArtifact> artifacts;
  final String reply;
  final String? state;
  final bool? criticalWritten;
  final String? displayText;
  final String emotion;
  final String? msgId;
  final String? turnId;
}

// ── 后端/资产诊断 ───────────────────────────────────────────────────────────

class BackendDiagnostics {
  const BackendDiagnostics({
    required this.backendBase,
    this.dataPath,
    this.dataPathError,
    this.dataPathForbidden = false,
    this.statusSummary,
    this.statusSummaryError,
    this.activeCharacter,
    this.activeCharacterError,
    this.lorebookCount,
    this.lorebookError,
    this.jailbreakCount,
    this.jailbreakError,
    this.dreamSettings,
    this.dreamSettingsError,
    this.phoneControlStatus,
    this.phoneControlStatusError,
  });

  final String backendBase;

  final String? dataPath;
  final String? dataPathError;
  // mobile profile token 拿不到 admin-only 的 /system/data-path 是预期行为，见
  // round-鉴权分层-scoped-tokens-移动端.md §2.3；渲染时不应视为故障。
  final bool dataPathForbidden;

  final BackendStatusSummary? statusSummary;
  final String? statusSummaryError;

  final BackendActiveCharacter? activeCharacter;
  final String? activeCharacterError;

  final int? lorebookCount;
  final String? lorebookError;

  final int? jailbreakCount;
  final String? jailbreakError;

  final BackendDreamSettingsSummary? dreamSettings;
  final String? dreamSettingsError;

  final BackendPhoneControlStatus? phoneControlStatus;
  final String? phoneControlStatusError;

  bool get dataPathIsSandbox =>
      dataPath != null && dataPath!.contains('test_sandbox');
}

/// GET /phone_control/status 的只读诊断：角色是否已授权 phone_control 工具 +
/// 视觉模型是否已配置。不含 api_key 等敏感字段本身，只是布尔判断。
class BackendPhoneControlStatus {
  const BackendPhoneControlStatus({
    required this.toolEnabled,
    required this.visionConfigured,
    this.charId,
  });

  factory BackendPhoneControlStatus.fromJson(Map<String, dynamic> json) {
    return BackendPhoneControlStatus(
      toolEnabled: json['tool_enabled'] == true,
      visionConfigured: json['vision_configured'] == true,
      charId: json['char_id']?.toString(),
    );
  }

  final bool toolEnabled;
  final bool visionConfigured;
  final String? charId;

  bool get ready => toolEnabled && visionConfigured;
}

/// POST /phone_control/debug/start 的响应：调试用，跳过 LLM 判断和 chat 二次确认，
/// 但仍然过 danger-mode 门禁，见 admin/routers/phone_control.py（Emerald-presence 仓库）。
class PhoneControlDebugResult {
  const PhoneControlDebugResult({required this.ok, required this.message});

  factory PhoneControlDebugResult.fromJson(Map<String, dynamic> json) {
    return PhoneControlDebugResult(
      ok: json['ok'] == true,
      message: (json['message'] ?? '').toString(),
    );
  }

  final bool ok;
  final String message;
}

class BackendStatusSummary {
  const BackendStatusSummary({
    this.llmModel,
    this.llmProvider,
    this.shortTermRounds,
  });

  factory BackendStatusSummary.fromJson(Map<String, dynamic> json) {
    final cs = json['config_summary'];
    final summary = cs is Map ? Map<String, dynamic>.from(cs) : json;
    return BackendStatusSummary(
      llmModel: summary['llm_model']?.toString(),
      llmProvider: summary['llm_provider']?.toString(),
      shortTermRounds: summary['short_term_rounds'] is num
          ? (summary['short_term_rounds'] as num).toInt()
          : null,
    );
  }

  final String? llmModel;
  final String? llmProvider;
  final int? shortTermRounds;
}

class BackendActiveCharacter {
  const BackendActiveCharacter({this.charId, this.name});

  factory BackendActiveCharacter.fromJson(Map<String, dynamic> json) {
    return BackendActiveCharacter(
      charId: json['char_id']?.toString(),
      name: json['name']?.toString(),
    );
  }

  final String? charId;
  final String? name;

  String get display {
    if (name != null && name!.isNotEmpty) return name!;
    if (charId != null && charId!.isNotEmpty) return charId!;
    return '（未知）';
  }
}

class BackendDreamSettingsSummary {
  const BackendDreamSettingsSummary({
    this.enableDreamLorebook,
    this.worldLayer,
    this.jailbreakPreset,
  });

  factory BackendDreamSettingsSummary.fromJson(Map<String, dynamic> json) {
    return BackendDreamSettingsSummary(
      enableDreamLorebook: json['enable_dream_lorebook'] as bool?,
      worldLayer: json['world_layer']?.toString(),
      jailbreakPreset: json['jailbreak_presets'] is List
          ? (json['jailbreak_presets'] as List).whereType<String>().join(', ')
          : json['jailbreak_preset']?.toString(),
    );
  }

  final bool? enableDreamLorebook;
  final String? worldLayer;
  final String? jailbreakPreset;
}

// ── W7：活动系统（阅读 / 五子棋 / 国际象棋 / 梦境预构） ──────────────────────────
