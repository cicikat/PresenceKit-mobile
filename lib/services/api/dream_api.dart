import 'dart:async';

import '../../models/app_models.dart'
    show
        DreamCapabilities,
        DreamChatResponse,
        DreamScenarioOption,
        DreamScenarioPace,
        DreamSettings,
        DreamState,
        DreamStats,
        DreamWakeResult,
        PromptAssetOption;
import '../../models/session_scope.dart';
import 'backend_transport.dart';

/// Domain endpoint group mixed into `BackendClient` (Phase 1 split of
/// backend_client.dart). Bodies are verbatim from the original class;
/// only references to transport-core privates were renamed to the
/// core's internal members.
mixin BackendDreamApi on BackendTransportCore {
  Future<Map<String, dynamic>> readDreamBook({
    required String token,
    required String charId,
    String? dreamId,
    int offset = 0,
  }) async {
    final idPattern = RegExp(r'^[a-zA-Z0-9_-]{1,160}$');
    if (!idPattern.hasMatch(charId) ||
        (dreamId != null && !idPattern.hasMatch(dreamId))) {
      throw const FormatException('Invalid dream scope');
    }
    final path = dreamId == null ? '/dream/archive' : '/dream/archive/$dreamId';
    final query = Uri(
      queryParameters: {
        'char_id': charId,
        if (dreamId == null) ...{'offset': '$offset', 'limit': '20'},
      },
    ).query;
    final response = await requestInternal('$path?$query', token: token);
    if (response['char_id'] != charId ||
        (dreamId != null && response['dream_id'] != dreamId)) {
      throw const FormatException('Dream scope changed');
    }
    return response;
  }

  Future<DreamState> loadDreamState({
    required String token,
    String? charId,
  }) async {
    return DreamState.fromJson(
      await requestInternal(
        '/dream/state${BackendTransportCore.charQueryInternal(charId)}',
        token: token,
      ),
    );
  }

  Future<DreamCapabilities> loadDreamCapabilities({
    required String token,
  }) async {
    return DreamCapabilities.fromJson(
      await requestInternal('/dream/capabilities', token: token),
    );
  }

  Future<List<DreamScenarioOption>> loadDreamScenarios({
    required String token,
  }) async {
    final json = await requestInternal('/dream/scenarios', token: token);
    final items = json['scenarios'];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map(
          (item) =>
              DreamScenarioOption.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((item) => item.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> previewDream(
    String token,
    Map<String, dynamic> body,
  ) async {
    final data = await requestInternal(
      '/dream/enter',
      token: token,
      method: 'POST',
      body: {...body, 'preview': true},
    );
    return Map<String, dynamic>.from(data['session_spec']['effective'] as Map);
  }

  Future<void> retryDreamOpening(String token, String dreamId) async {
    await requestInternal(
      '/dream/enter',
      token: token,
      method: 'POST',
      body: {'retry_opening': true, 'dream_id': dreamId},
    );
  }

  Future<void> reviseDream(
    String token,
    String dreamId,
    int revision,
    Map<String, dynamic> changes,
  ) async {
    await requestInternal(
      '/dream/session',
      token: token,
      method: 'PATCH',
      body: {'dream_id': dreamId, 'revision': revision, 'changes': changes},
    );
  }

  Future<bool> enterDream({
    required String token,
    String? charId,
    String? dreamMode,
    String? scriptId,
    int? scenarioGraphVersion,
  }) => enterConfiguredDream(
    token: token,
    charId: charId,
    dreamMode: dreamMode,
    scriptId: scriptId,
    scenarioGraphVersion: scenarioGraphVersion,
    choices: const {},
  );

  Future<bool> enterConfiguredDream({
    required Map<String, dynamic> choices,
    required String token,
    String? charId,
    String? dreamMode,
    String? scriptId,
    int? scenarioGraphVersion,
  }) async {
    final cleaned = SessionScope.normalize(charId);
    final mode = dreamMode?.trim();
    final script = scriptId?.trim();
    final d = await requestInternal(
      '/dream/enter',
      token: token,
      method: 'POST',
      body: {
        if (cleaned != null) 'char_id': cleaned,
        if (choices.isNotEmpty) 'session_choices': choices,
        if (mode != null && mode.isNotEmpty) 'dream_mode': mode,
        if (script != null && script.isNotEmpty) 'script_id': script,
        if (mode == 'scenario' && scenarioGraphVersion == 1)
          'scenario_graph_version': 1,
      },
    );
    if (mode != null && mode.isNotEmpty) {
      final returnedMode = d['dream_mode']?.toString().trim();
      if (returnedMode != null &&
          returnedMode.isNotEmpty &&
          returnedMode != mode) {
        return false;
      }
    }
    return d['ok'] == true;
  }

  Future<DreamChatResponse> sendDreamChat(
    String message, {
    required String token,
  }) async {
    return DreamChatResponse.fromJson(
      await requestInternal(
        '/dream/chat',
        token: token,
        method: 'POST',
        body: {'message': message},
        timeout: const Duration(seconds: 120),
      ),
    );
  }

  Future<DreamChatResponse> sendDreamHandoff(
    String message, {
    required String token,
    required String dreamId,
    required int revision,
  }) async {
    return DreamChatResponse.fromJson(
      await requestInternal(
        '/dream/chat',
        token: token,
        method: 'POST',
        body: {
          'dream_id': dreamId,
          'expected_revision': revision,
          'message': message,
        },
        timeout: const Duration(seconds: 120),
      ),
    );
  }

  Future<DreamChatResponse> submitDreamChoice({
    required String token,
    required String dreamId,
    required String choiceId,
    required String choiceToken,
    required int turn,
  }) async {
    return DreamChatResponse.fromJson(
      await requestInternal(
        '/dream/chat',
        token: token,
        method: 'POST',
        body: {
          'dream_id': dreamId,
          'choice': {'id': choiceId, 'token': choiceToken, 'turn': turn},
        },
        timeout: const Duration(seconds: 120),
      ),
    );
  }

  Future<DreamScenarioPace?> changeDreamPace({
    required String token,
    required String dreamId,
    required String mode,
    required bool paused,
    required int version,
  }) async {
    final decoded = await requestInternal(
      '/dream/chat',
      token: token,
      method: 'POST',
      body: {
        'dream_id': dreamId,
        'pace': {'mode': mode, 'paused': paused, 'version': version},
      },
    );
    return DreamScenarioPace.tryParse(decoded['pace']);
  }

  Future<DreamWakeResult> exitDream({required String token}) async {
    return DreamWakeResult.fromJson(
      await requestInternal(
        '/dream/exit',
        token: token,
        method: 'POST',
        body: const {},
      ),
    );
  }

  Future<DreamStats> loadDreamStats({
    required String token,
    String? charId,
  }) async {
    return DreamStats.fromJson(
      await requestInternal(
        '/dream/stats${BackendTransportCore.charQueryInternal(charId)}',
        token: token,
      ),
    );
  }

  /// 软挽留闸门：不在梦中/已经挽留过一次/未达挽留门槛 → 直接硬退（exited=true）。
  /// 否则返回 retained=true + 一句挽留台词，交给 UI 询问用户"留下"还是"还是要走"。
  Future<DreamWakeResult> dreamWake({required String token}) async {
    return DreamWakeResult.fromJson(
      await requestInternal(
        '/dream/wake',
        token: token,
        method: 'POST',
        body: const {},
      ),
    );
  }

  /// 挽留后选择"留下"：status 回到 DREAM_ACTIVE，梦境继续。
  Future<void> dreamResume({required String token}) async {
    final result = await requestInternal(
      '/dream/resume',
      token: token,
      method: 'POST',
      body: const {},
    );
    if (result['ok'] != true || result['resumed'] == false) {
      throw BackendException(
        result['error']?.toString() ?? 'Dream resume failed',
      );
    }
  }

  Future<DreamSettings> loadDreamSettings({
    required String token,
    String? charId,
  }) async {
    return DreamSettings.fromJson(
      await requestInternal(
        '/dream/settings${BackendTransportCore.charQueryInternal(charId)}',
        token: token,
      ),
    );
  }

  Future<List<PromptAssetOption>> loadDreamOptions({
    required String token,
    required bool worlds,
  }) async {
    final key = worlds ? 'worlds' : 'presets';
    final json = await requestInternal('/dream/$key', token: token);
    final items = json[key];
    return items is List
        ? items
              .map((item) {
                if (item is Map) {
                  return PromptAssetOption(
                    id: (item['id'] ?? item['name'] ?? '').toString(),
                    label: (item['label'] ?? item['name'] ?? item['id'] ?? '')
                        .toString(),
                  );
                }
                return PromptAssetOption.fromJson(item);
              })
              .where((o) => o.id.isNotEmpty)
              .toList()
        : [];
  }

  Future<DreamSettings> updateDreamSettings({
    String? etag,
    required String token,
    String? charId,
    bool? enableDreamLorebook,
    String? worldLayer,
    String? jailbreakPreset,
    List<String>? jailbreakPresets,
    String? memoryAccess,
    String? boundaryLevel,
    String? lucidMode,
  }) async {
    final cleaned = SessionScope.normalize(charId);
    final decoded = await requestInternal(
      '/dream/settings',
      token: token,
      method: 'PATCH',
      body: {
        if (cleaned != null) 'char_id': cleaned,
        if (etag != null) 'etag': etag,
        if (enableDreamLorebook != null)
          'enable_dream_lorebook': enableDreamLorebook,
        if (memoryAccess != null) 'memory_access': memoryAccess,
        if (boundaryLevel != null) 'boundary_level': boundaryLevel,
        if (lucidMode != null) 'lucid_mode': lucidMode,
        if (worldLayer != null) 'world_layer': worldLayer,
        if (jailbreakPreset != null) 'jailbreak_preset': jailbreakPreset,
        if (jailbreakPresets != null) 'jailbreak_presets': jailbreakPresets,
      },
    );
    final settings = decoded['settings'];
    return DreamSettings.fromJson(
      settings is Map
          ? {
              ...Map<String, dynamic>.from(settings),
              'char_id': decoded['char_id'] ?? cleaned,
              'etag': decoded['etag'],
            }
          : decoded,
    );
  }
}
