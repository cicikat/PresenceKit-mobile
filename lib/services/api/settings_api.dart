import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../models/app_models.dart'
    show
        JailbreakEntry, LoreEntry, PromptAssets;
import '../../models/session_scope.dart';
import '../http_request_budget.dart';
import 'backend_transport.dart';

/// Domain endpoint group mixed into `BackendClient` (Phase 1 split of
/// backend_client.dart). Bodies are verbatim from the original class;
/// only references to transport-core privates were renamed to the
/// core's internal members.
mixin BackendSettingsApi on BackendTransportCore {
  String? _voiceText;

  String? _voiceReceipt;

  VoiceInputScope? _voiceScope;

  bool Function()? _voiceIsCurrent;

  int _voiceRequest = 0;

  DateTime? _voiceExpires;

  Future<SessionScopeCapability> loadSessionScopeCapability({
    required String token,
  }) async {
    try {
      final decoded = await requestInternal('/auth/whoami', token: token);
      return SessionScopeCapability.fromWhoami(decoded);
    } on BackendException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) {
        return SessionScopeCapability.unsupported;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> modelRouting({
    required String token,
    required bool Function() canDispatch,
    String? activeRouting,
  }) => requestInternal(
    '/settings/model-routing',
    token: token,
    canDispatch: canDispatch,
    method: activeRouting == null ? 'GET' : 'PUT',
    body: activeRouting == null ? null : {'active_routing': activeRouting},
  );

  Future<Map<String, dynamic>> phoneUsage({
    required String token,
    required String sessionId,
    required bool Function() canDispatch,
    String method = 'GET',
    Map<String, dynamic>? body,
  }) => requestInternal(
    '/sensor/phone-usage', token: token, sessionId: sessionId,
    method: method, body: body, canDispatch: canDispatch,
    timeout: const Duration(seconds: 8),
  );

  Future<void> pushAmbient({
    required String token,
    required String sessionId,
    required Map<String, dynamic> observation,
  }) async {
    await requestInternal(
      '/sensor/ambient',
      token: token,
      method: 'POST',
      sessionId: sessionId,
      body: observation,
      timeout: const Duration(seconds: 8),
    );
  }

  Future<Map<String, dynamic>> loadAmbientPolicy({
    required String token,
    required String sessionId,
  }) => requestInternal(
    '/sensor/ambient/policy',
    token: token,
    sessionId: sessionId,
    timeout: const Duration(seconds: 8),
  );

  Future<Map<String, dynamic>> saveAmbientPolicy({
    required String token,
    required String sessionId,
    required Map<String, dynamic> patch,
  }) => requestInternal(
    '/sensor/ambient/policy',
    token: token,
    sessionId: sessionId,
    method: 'PATCH',
    body: patch,
    timeout: const Duration(seconds: 8),
  );

  Future<PresenceSessionGrant> createPresenceSession({
    required String token,
    required String charId,
  }) async {
    final cleaned = SessionScope.normalize(charId);
    if (cleaned == null) {
      throw const BackendException('character_unavailable', statusCode: 422);
    }
    try {
      return PresenceSessionGrant.fromJson(
        await requestInternal(
          '/v1/sessions',
          token: token,
          method: 'POST',
          body: {'char_id': cleaned, 'domain': 'reality'},
        ),
      );
    } on FormatException {
      throw const BackendException('invalid session grant');
    }
  }

  Future<Map<String, dynamic>> synthesizeMobileVoice(
    String text, {
    required String token,
  }) => requestInternal(
    '/tts/synthesize',
    token: token,
    method: 'POST',
    body: {'text': text, 'emotion': 'neutral', 'scene': 'mobile'},
    timeout: const Duration(seconds: 120),
  );

  void _clearVoiceReceipt() {
    _voiceReceipt = null;
    _voiceText = null;
    _voiceScope = null;
    _voiceIsCurrent = null;
    _voiceExpires = null;
  }

  void invalidateVoiceReceipts() {
    _voiceRequest++;
    _clearVoiceReceipt();
  }

  String? takeVoiceReceipt(String message, {required VoiceInputScope? scope}) {
    if (!(_voiceExpires?.isAfter(transportNow()) ?? false) ||
        _voiceScope?.grant.isExpired == true ||
        _voiceIsCurrent?.call() != true) {
      _clearVoiceReceipt();
      return null;
    }
    if (_voiceScope?.matches(scope) != true) return null;
    final receipt = _voiceText?.trim() == message.trim() ? _voiceReceipt : null;
    _clearVoiceReceipt();
    return receipt;
  }

  Future<PromptAssets> loadPromptAssets({required String token}) async {
    return PromptAssets.fromJson(
      await requestInternal('/settings/prompt-assets', token: token),
    );
  }

  Future<PromptAssets> updatePromptAssets({
    required String token,
    String? activeCharacter,
  }) async {
    final decoded = await requestInternal(
      '/settings/prompt-assets',
      token: token,
      method: 'PATCH',
      body: {if (activeCharacter != null) 'active_character': activeCharacter},
    );
    final active = decoded['active'];
    final current = await loadPromptAssets(token: token);
    return active is Map
        ? PromptAssets.fromJson({
            'characters': current.characters
                .map((item) => {'id': item.id, 'label': item.label})
                .toList(),
            'active': Map<String, dynamic>.from(active),
          })
        : current;
  }

  /// 与 desktop EntryManager 同端点(全量 CRUD,含标签字段),取代旧的
  /// /settings/prompt-assets 聚合 enabled_lorebooks——那套已经和 desktop 的
  /// 单条目 enabled 字段脱节,数量和展示名都会跟 desktop 对不上。
  Future<List<LoreEntry>> loadLoreEntries({required String token}) async {
    final decoded = await requestInternal('/lorebook', token: token);
    final entries = decoded['entries'];
    if (entries is! List) return const [];
    return entries
        .whereType<Map>()
        .map((item) => LoreEntry.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> setLoreEntryEnabled({
    required String token,
    required LoreEntry entry,
    required bool enabled,
  }) async {
    await requestInternal(
      '/lorebook/${entry.id}',
      token: token,
      method: 'PATCH',
      body: entry.toJson(enabled: enabled),
    );
  }

  Future<List<JailbreakEntry>> loadJailbreakEntries({
    required String token,
  }) async {
    final decoded = await requestInternal('/jailbreak-entries', token: token);
    final entries = decoded['entries'];
    if (entries is! List) return const [];
    return entries
        .whereType<Map>()
        .map((item) => JailbreakEntry.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> setJailbreakEntryEnabled({
    required String token,
    required JailbreakEntry entry,
    required bool enabled,
  }) async {
    await requestInternal(
      '/jailbreak-entries/${entry.id}',
      token: token,
      method: 'PATCH',
      body: entry.toJson(enabled: enabled),
    );
  }

  /// 语音输入：上传本机录音文件（m4a），返回转写文本。
  Future<String> transcribeAudio({
    required String filePath,
    required String token,
    required VoiceInputScope scope,
    required bool Function() isCurrent,
    String channel = 'mobile',
  }) async {
    if (!isCurrent() || scope.grant.isExpired) {
      throw const BackendException('session_scope_stale');
    }
    invalidateVoiceReceipts();
    final requestId = _voiceRequest;
    void checkCurrent() {
      if (requestId != _voiceRequest || !isCurrent() || scope.grant.isExpired) {
        throw const BackendException('session_scope_stale');
      }
    }

    final file = File(filePath);
    if (!await file.exists()) {
      throw const BackendException('录音文件不存在');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const BackendException('录音内容为空');
    }
    checkCurrent();
    final client = transportHttpClientFactory()
      ..connectionTimeout = const Duration(seconds: 8);
    final budget = HttpRequestBudget(client, const Duration(seconds: 60));
    try {
      final endpoint = await budget.wait(
        endpointInternal('/transcribe', token: token),
      );
      checkCurrent();
      final request = await budget.open(client.postUrl(endpoint));
      checkCurrent();
      request.followRedirects = false;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(presenceSessionHeader, scope.grant.sessionId);
      final boundary =
          '----presence-mobile-${DateTime.now().millisecondsSinceEpoch}';
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );

      void writeTextField(String name, String value) {
        request.add(
          utf8.encode(
            '--$boundary\r\n'
            'Content-Disposition: form-data; name="$name"\r\n\r\n'
            '$value\r\n',
          ),
        );
      }

      writeTextField('channel', channel);
      request.add(
        utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="file"; filename="voice_input.m4a"\r\n'
          'Content-Type: audio/mp4\r\n\r\n',
        ),
      );
      request.add(bytes);
      request.add(utf8.encode('\r\n'));
      request.add(utf8.encode('--$boundary--\r\n'));

      final response = await budget.wait(request.close());
      final body = await budget.wait(response.transform(utf8.decoder).join());
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw BackendException(
          BackendTransportCore.extractErrorInternal(body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const BackendException('语音转写返回格式不是 JSON object');
      }
      final text = decoded['text'];
      final receipt = decoded['audio_perception_id'];
      checkCurrent();
      if (text is String && receipt is String && receipt.length <= 128) {
        _voiceText = text;
        _voiceReceipt = receipt;
        _voiceScope = scope;
        _voiceIsCurrent = isCurrent;
        _voiceExpires = transportNow().add(const Duration(minutes: 5));
      }
      return text is String ? text : '';
    } on HttpRequestCancelled {
      throw const BackendRequestCancelled();
    } on TimeoutException {
      throw const BackendException('语音转写响应超时');
    } on SocketException {
      throw const BackendException('连不上后端：请确认后端已启动，或 adb reverse 已生效');
    } on FormatException {
      throw const BackendException('语音转写返回不是有效 JSON');
    } finally {
      budget.close();
    }
  }

  /// 传感器上报：步数/电量/充电状态/亮屏次数，均可选，有什么传什么。
  ///
  /// `charging` / `plugged` 读不到时整个 key 省略，而不是发 false —— 后端据此
  /// 区分"没在充电"和"不知道"，层 3.7 只在确定充电时加后缀。
  Future<void> pushSensorData({
    required String token,
    int? observedAt,
    int? steps,
    int? battery,
    bool? charging,
    String? plugged,
    int? screenSessions,
  }) async {
    await requestInternal(
      '/sensor/push',
      token: token,
      method: 'POST',
      body: {
        if (observedAt != null) 'observed_at': observedAt,
        if (steps != null) 'steps': steps,
        if (battery != null) 'battery': battery,
        if (charging != null) 'charging': charging,
        if (plugged != null) 'plugged': plugged,
        if (screenSessions != null) 'screen_sessions': screenSessions,
      },
    );
  }
}
