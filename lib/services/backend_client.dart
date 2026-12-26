import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../models/app_models.dart'
    show
        BackendActiveCharacter, BackendDiagnostics, BackendDreamSettingsSummary, BackendPhoneControlStatus, BackendStatusSummary, BehaviorDecisionStatus, PhoneControlDebugResult;
import '../models/screen_context.dart';
import 'api/activity_api.dart';
import 'api/capability_api.dart';
import 'api/studio_api.dart';
import 'api/backend_transport.dart';
import 'api/chat_api.dart';
import 'api/dream_api.dart';
import 'api/dream_rpg_api.dart';
import 'api/memory_api.dart';
import 'api/settings_api.dart';
import 'api/vault_api.dart';

export 'api/backend_transport.dart';

/// HTTP client for the PresenceKit backend.
///
/// Phase 1 split: the transport pipeline lives in
/// `api/backend_transport.dart` (`BackendTransportCore`) and the domain
/// endpoint groups in `api/chat_api.dart`, `api/dream_api.dart`,
/// `api/activity_api.dart` and `api/settings_api.dart` as mixins mixed
/// in below. The public API of this class is unchanged. Diagnostics,
/// behaviour-test and screen-context push endpoints stay in this file.
class BackendClient extends BackendTransportCore
    with
        BackendChatApi,
        BackendDreamApi,
        BackendDreamRpgApi,
        BackendActivityApi,
        BackendSettingsApi,
        BackendVaultApi,
        BackendCapabilityApi,
        BackendStudioApi,
        BackendMemoryApi {
  BackendClient({
    required super.baseUrl,
    required super.settingsStore,
    @visibleForTesting super.httpClientFactory,
    @visibleForTesting super.now,
  });

  // ── W8：群聊 Stage ─────────────────────────────────────────────────────────

  Future<void> pushScreenContext(
    ScreenContextSnapshot snapshot, {
    required String token,
  }) async {
    await requestInternal(
      '/sensor/realtime',
      token: token,
      method: 'POST',
      body: snapshot.toRealtimePayload(),
      expectJson: false,
    );
  }

  // 前台是本 App 自身时，只发焦点信号，不带任何正文。
  Future<void> pushSelfFocusSignal({required String token}) async {
    await requestInternal(
      '/sensor/realtime',
      token: token,
      method: 'POST',
      body: {
        'window_seconds': 45,
        'ts': DateTime.now().millisecondsSinceEpoch / 1000,
        'sensor_version': 'android_accessibility_1.0',
        'input': {
          'keystrokes': 0,
          'mouse_clicks': 0,
          'mouse_distance_px': 0,
          'idle_seconds': 0,
        },
        'focus': {
          'app': 'self',
          'title_hint': 'presence_app',
          'switch_count': 0,
        },
        'screen': {
          'package_name': 'self',
          'app_label': '',
          'window_title': '',
          'visible_text': <String>[],
          'clickable_text': <String>[],
        },
      },
      expectJson: false,
    );
  }

  Future<void> pushMobileBehaviorTest({
    required String token,
    required String userId,
    required String content,
    required String kind,
    required String delivery,
  }) async {
    await requestInternal(
      '/mobile/push',
      token: token,
      method: 'POST',
      body: {
        'user_id': userId,
        'content': content,
        'behavior': {
          'kind': kind,
          'delivery': delivery,
          'requires_confirmation':
              kind == 'lock_screen_confirm' || kind == 'takeout_overlay',
          'prompt_kind': 'debug_test',
          'cooldown_key': 'debug:$kind',
          'score': 99,
          'risk': kind == 'notify' ? 10 : 25,
          'reason': '手机端调试按钮',
          'facts': ['来自能力检查页的主动行为测试'],
          'allowed_actions': ['debug'],
          'blocked_actions': ['payment', 'submit_order'],
        },
      },
      expectJson: false,
    );
  }

  Future<BehaviorDecisionStatus> loadBehaviorDecisionStatus({
    required String token,
  }) async {
    return BehaviorDecisionStatus.fromJson(
      await requestInternal('/sensor/behavior/status', token: token),
    );
  }

  // ── 后端/资产诊断（只读） ──────────────────────────────────────────────────

  Future<BackendDiagnostics> fetchDiagnostics({required String token}) async {
    final results = await Future.wait([
      requestInternal(
        '/system/data-path',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
      Future<Object?>.value(null),
      requestInternal(
        '/status',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
      requestInternal(
        '/characters/active-info',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
      requestInternal(
        '/lorebook',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
      requestInternal(
        '/jailbreak-entries',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
      requestInternal(
        '/dream/settings',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
      requestInternal(
        '/phone_control/status',
        token: token,
      ).then<Object?>((d) => d).catchError((e) => e),
    ]);

    String errMsg(Object? r) =>
        r is Exception ? r.toString() : (r is Error ? r.toString() : '读取失败');

    String? dataPath;
    String? dataPathError;
    bool dataPathForbidden = false;
    if (results[0] is Map<String, dynamic>) {
      dataPath = (results[0] as Map<String, dynamic>)['data_prefix']
          ?.toString();
    } else if (results[0] is BackendException &&
        (results[0] as BackendException).statusCode == 403) {
      // mobile token 预期拿不到 admin-only 的 /system/data-path，见 round-鉴权分层-scoped-tokens-移动端.md §2.3
      dataPathForbidden = true;
    } else {
      dataPathError = errMsg(results[0]);
    }

    BackendStatusSummary? statusSummary;
    String? statusSummaryError;
    if (results[2] is Map<String, dynamic>) {
      statusSummary = BackendStatusSummary.fromJson(
        results[2] as Map<String, dynamic>,
      );
    } else {
      statusSummaryError = errMsg(results[2]);
    }

    BackendActiveCharacter? activeCharacter;
    String? activeCharacterError;
    if (results[3] is Map<String, dynamic>) {
      activeCharacter = BackendActiveCharacter.fromJson(
        results[3] as Map<String, dynamic>,
      );
    } else {
      activeCharacterError = errMsg(results[3]);
    }

    int? lorebookCount;
    String? lorebookError;
    if (results[4] is Map<String, dynamic>) {
      final raw = (results[4] as Map<String, dynamic>)['entries'];
      lorebookCount = raw is List ? raw.length : 0;
    } else {
      lorebookError = errMsg(results[4]);
    }

    int? jailbreakCount;
    String? jailbreakError;
    if (results[5] is Map<String, dynamic>) {
      final raw = (results[5] as Map<String, dynamic>)['entries'];
      jailbreakCount = raw is List ? raw.length : 0;
    } else {
      jailbreakError = errMsg(results[5]);
    }

    BackendDreamSettingsSummary? dreamSettings;
    String? dreamSettingsError;
    if (results[6] is Map<String, dynamic>) {
      dreamSettings = BackendDreamSettingsSummary.fromJson(
        results[6] as Map<String, dynamic>,
      );
    } else {
      dreamSettingsError = errMsg(results[6]);
    }

    BackendPhoneControlStatus? phoneControlStatus;
    String? phoneControlStatusError;
    if (results[7] is Map<String, dynamic>) {
      phoneControlStatus = BackendPhoneControlStatus.fromJson(
        results[7] as Map<String, dynamic>,
      );
    } else {
      phoneControlStatusError = errMsg(results[7]);
    }

    return BackendDiagnostics(
      backendBase: baseUrl,
      dataPath: dataPath,
      dataPathError: dataPathError,
      dataPathForbidden: dataPathForbidden,
      statusSummary: statusSummary,
      statusSummaryError: statusSummaryError,
      activeCharacter: activeCharacter,
      activeCharacterError: activeCharacterError,
      lorebookCount: lorebookCount,
      lorebookError: lorebookError,
      jailbreakCount: jailbreakCount,
      jailbreakError: jailbreakError,
      dreamSettings: dreamSettings,
      dreamSettingsError: dreamSettingsError,
      phoneControlStatus: phoneControlStatus,
      phoneControlStatusError: phoneControlStatusError,
    );
  }

  /// 调试用：跳过 LLM 判断和 chat 内二次确认，直接发起一次手机自动化任务；
  /// 后端按当前角色权限和连接条件执行，无需切换模式，
  /// 不是异常——调用方按 PhoneControlDebugResult.ok 判断，不要用 try/catch 分流。
  Future<PhoneControlDebugResult> debugStartPhoneControl({
    required String task,
    required String token,
    String? userId,
  }) async {
    final decoded = await requestInternal(
      '/phone_control/debug/start',
      token: token,
      method: 'POST',
      body: {
        'task': task,
        if (userId != null && userId.isNotEmpty) 'user_id': userId,
      },
    );
    return PhoneControlDebugResult.fromJson(decoded);
  }

  @visibleForTesting
  static String debugExtractError(String body, int statusCode) =>
      BackendTransportCore.extractErrorInternal(body, statusCode);
}
