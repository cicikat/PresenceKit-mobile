import '../../models/conversation_calendar.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../models/app_models.dart'
    show
        BackendChatResponse,
        ChatLogDates,
        ChatLogDay,
        MobileActivationResult,
        MobilePollResult,
        ReplyTarget;
import '../../models/screen_context.dart';
import '../../models/chat_delivery_receipt.dart';
import '../../models/chat_task.dart';
import '../http_request_budget.dart';
import '../mobile_realtime_socket.dart';
import 'backend_transport.dart';

/// Domain endpoint group mixed into `BackendClient` (Phase 1 split of
/// backend_client.dart). Bodies are verbatim from the original class;
/// only references to transport-core privates were renamed to the
/// core's internal members.
mixin BackendChatApi on BackendTransportCore {
  Future<Map<String, dynamic>> bubbleMoods({
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
    required Map<String, dynamic> body,
  }) => requestInternal('/v1/chat/moods', method: 'POST', body: body,
    token: token, sessionId: sessionId, canDispatch: stillCurrent,
    timeout: const Duration(seconds: 6));

  Future<List<ChatTask>> chatTasks({
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
  }) async {
    final data = await requestInternal(
      '/v1/chat/tasks',
      token: token,
      sessionId: sessionId,
      canDispatch: stillCurrent,
      timeout: const Duration(seconds: 8),
    );
    final rows = data['tasks'];
    if (rows is! List) throw const BackendException('invalid_task_list');
    return rows.map(ChatTask.parse).whereType<ChatTask>().toList();
  }

  Future<bool> acknowledgeTaskReply({
    required String taskId,
    required String messageId,
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
  }) async {
    final response = await requestInternal(
      '/v1/chat/tasks/ack',
      method: 'POST',
      token: token,
      sessionId: sessionId,
      body: {'task_id': taskId, 'msg_id': messageId},
      canDispatch: stillCurrent,
      timeout: const Duration(seconds: 8),
      useSharedClient: false,
    );
    return response['ok'] == true;
  }

  void cancelMobileRealtime() {
    for (final client in transportMobileUpgrades.toList()) {
      client.close(force: true);
    }
    transportMobileUpgrades.clear();
  }

  Future<Map<String, dynamic>> mobileRealtimeCapability({
    required String token,
  }) => requestInternal('/mobile/realtime', token: token);

  Future<void> reportMobileRealtimeMetric(
    String kind,
    int value, {
    required String token,
  }) async {
    await requestInternal(
      '/mobile/realtime/metric',
      token: token,
      method: 'POST',
      body: {'kind': kind, 'value': value},
      timeout: const Duration(seconds: 5),
    );
  }

  Future<Map<String, dynamic>> mobileFinalHistory({
    required String token,
    required String sessionId,
    int? before,
  }) => requestInternal(
    '/mobile/history${before == null ? '' : '?before=$before'}',
    token: token,
    sessionId: sessionId,
  );

  Future<MobileRealtimeSocket> openMobileRealtime({
    required String token,
    required String sessionId,
    required String clientId,
  }) async {
    final endpoint = await endpointInternal('/ws/mobile', token: token);
    final client = transportHttpClientFactory();
    transportMobileUpgrades.add(client);
    try {
      return await MobileRealtimeSocket.connect(
        endpoint.replace(scheme: endpoint.scheme == 'https' ? 'wss' : 'ws'),
        token: token,
        sessionId: sessionId,
        clientId: clientId,
        client: client,
      );
    } finally {
      transportMobileUpgrades.remove(client);
    }
  }

  void cancelMobileReceive() {
    for (final budget in transportMobileReceives.toList()) {
      budget.cancel();
    }
  }

  Future<ConversationCalendar> fetchConversationCalendar({
    required String token,
    String period = 'month',
    String? date,
    String? character,
    String? start,
    String? end,
    String? sessionId,
  }) async {
    final query = Uri(
      queryParameters: {
        'period': period,
        if (date != null) 'date': date,
        if (character != null) 'char_id': character,
        if (start != null) 'start': start,
        if (end != null) 'end': end,
      },
    ).query;
    return ConversationCalendar.fromJson(
      await requestInternal(
        '/chat-log/stats/calendar?$query',
        token: token,
        sessionId: sessionId,
      ),
    );
  }

  /// Fetch a character-sent artifact (download or read-only preview body).
  /// Only the fixed `/chat/artifacts/{32-hex id}[/preview]` shapes are allowed.
  Future<Uint8List> downloadChatArtifact(
    String path, {
    required String token,
    String? sessionId,
    void Function(int received, int? total)? onProgress,
    Duration timeout = const Duration(seconds: 60),
    int maxBytes = 2 * 1024 * 1024,
  }) async {
    if (!RegExp(
      r'^/chat/artifacts/[0-9a-fA-F]{32}(/preview)?$',
    ).hasMatch(path)) {
      throw const BackendException('文件地址不合法');
    }
    final client = transportHttpClientFactory()
      ..connectionTimeout = const Duration(seconds: 8);
    final budget = HttpRequestBudget(client, timeout);
    try {
      final endpoint = await budget.wait(endpointInternal(path, token: token));
      final request = await budget.open(client.getUrl(endpoint));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final scoped = sessionId?.trim();
      if (scoped != null && scoped.isNotEmpty) {
        request.headers.set(presenceSessionHeader, scoped);
      }
      final response = await budget.wait(request.close());
      final total = response.contentLength >= 0 ? response.contentLength : null;
      if (total != null && total > maxBytes) {
        throw const BackendException('文件过大，无法在手机上处理');
      }
      final builder = BytesBuilder(copy: false);
      var received = 0;
      await budget.wait(
        response.forEach((chunk) {
          budget.check();
          received += chunk.length;
          if (received > maxBytes) {
            throw const BackendException('文件过大，无法在手机上处理');
          }
          builder.add(chunk);
          onProgress?.call(received, total);
        }),
      );
      final bytes = builder.takeBytes();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final text = utf8.decode(bytes, allowMalformed: true);
        throw BackendException(
          response.statusCode == 404
              ? '文件已不存在或已过期'
              : BackendTransportCore.extractErrorInternal(
                  text,
                  response.statusCode,
                ),
          statusCode: response.statusCode,
        );
      }
      return Uint8List.fromList(bytes);
    } on HttpRequestCancelled {
      throw const BackendRequestCancelled();
    } on TimeoutException {
      throw const BackendException('后端响应超时');
    } on SocketException {
      throw const BackendException('连不上后端：请确认网络或后端已启动');
    } finally {
      budget.close();
    }
  }

  Future<Uint8List> downloadChatMedia(
    String sha256, {
    required String token,
    Duration timeout = const Duration(seconds: 30),
    String? sessionId,
  }) async {
    final digest = sha256.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
      throw const BackendException('媒体指纹不合法');
    }
    final client = transportHttpClientFactory()
      ..connectionTimeout = const Duration(seconds: 8);
    final budget = HttpRequestBudget(client, timeout);
    try {
      final endpoint = await budget.wait(
        endpointInternal('/chat/media/$digest', token: token),
      );
      final request = await budget.open(client.getUrl(endpoint));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final scoped = sessionId?.trim();
      if (scoped != null && scoped.isNotEmpty) {
        request.headers.set(presenceSessionHeader, scoped);
      }
      final response = await budget.wait(request.close());
      final builder = BytesBuilder(copy: false);
      await budget.wait(
        response.forEach((chunk) {
          budget.check();
          builder.add(chunk);
        }),
      );
      final bytes = builder.takeBytes();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final text = utf8.decode(bytes, allowMalformed: true);
        throw BackendException(
          BackendTransportCore.extractErrorInternal(text, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return Uint8List.fromList(bytes);
    } on HttpRequestCancelled {
      throw const BackendRequestCancelled();
    } on TimeoutException {
      throw const BackendException('后端响应超时');
    } on SocketException {
      throw const BackendException('连不上后端：请确认后端已启动，或 adb reverse 已生效');
    } finally {
      budget.close();
    }
  }

  Future<Map<String, dynamic>> conversationState({
    required String token,
    required String sessionId,
  }) => requestInternal(
    '/conversation/state',
    token: token,
    sessionId: sessionId,
  );

  Future<Map<String, dynamic>> conversationAction(
    String action,
    String id, {
    required String token,
    required String sessionId,
    Map<String, dynamic>? body,
  }) {
    final key = Uri.encodeComponent(id);
    final path = switch (action) {
      'stop' => '/conversation/executions/$key/stop',
      'stop_request' => '/conversation/requests/$key/stop',
      'delete' => '/conversation/turns/$key/delete',
      _ => throw ArgumentError.value(action),
    };
    return requestInternal(
      path,
      method: 'POST',
      token: token,
      sessionId: sessionId,
      body: body ?? {},
    );
  }

  Future<ChatLogDates> loadChatLogDates({
    required String token,
    String? sessionId,
    String? characterId,
  }) async {
    return ChatLogDates.fromJson(
      await requestInternal(
        '/chat-log/dates${_legacyCharQuery(sessionId, characterId)}',
        token: token,
        sessionId: sessionId,
      ),
    );
  }

  Future<ChatLogDay> loadChatLogDay(
    String date, {
    required String token,
    String? sessionId,
    String? characterId,
  }) async {
    return ChatLogDay.fromJson(
      await requestInternal(
        '/chat-log/$date${_legacyCharQuery(sessionId, characterId)}',
        token: token,
        sessionId: sessionId,
      ),
    );
  }

  static String _legacyCharQuery(String? sessionId, String? characterId) {
    if (sessionId != null && sessionId.trim().isNotEmpty) return '';
    return BackendTransportCore.charQueryInternal(characterId);
  }

  Future<MobileActivationResult> activateMobile({required String token}) async {
    return MobileActivationResult.fromJson(
      await requestInternal(
        '/mobile/activate',
        token: token,
        method: 'POST',
        body: const {},
      ),
    );
  }

  Future<MobileActivationResult> deactivateMobile({
    required String token,
  }) async {
    return MobileActivationResult.fromJson(
      await requestInternal(
        '/mobile/deactivate',
        token: token,
        method: 'POST',
        body: const {},
      ),
    );
  }

  Future<MobilePollResult> pollMobile({
    required String token,
    int limit = 20,
    int? after,
    int waitSeconds = 0,
  }) async {
    final afterQuery = after == null ? '' : '&after=$after';
    final waitQuery = waitSeconds > 0 ? '&wait=$waitSeconds' : '';
    final d = await requestInternal(
      '/mobile/poll?limit=$limit$afterQuery$waitQuery',
      token: token,
      timeout: Duration(seconds: waitSeconds > 0 ? waitSeconds + 10 : 20),
      useSharedClient: waitSeconds <= 0,
    );
    return MobilePollResult.fromJson(d);
  }

  Future<void> ackMobile({required String token, required int ackSeq}) async {
    final response = await requestInternal(
      '/mobile/ack',
      token: token,
      method: 'POST',
      body: {'ack_seq': ackSeq},
    );
    if (response['ok'] != true) {
      throw BackendException(
        response['error']?.toString() ??
            'mobile channel acknowledgement failed',
      );
    }
  }

  Future<String> loadTurnReasoning(
    String turnId, {
    required String token,
    String? sessionId,
  }) async {
    final result = await requestInternal(
      '/chat/turns/${Uri.encodeComponent(turnId)}/reasoning',
      token: token,
      sessionId: sessionId,
    );
    if (result['turn_id'] != turnId) {
      throw const BackendException('Invalid reasoning response');
    }
    final entries = result['entries'];
    if (entries is! List) return '';
    return entries
        .whereType<Map>()
        .expand(
          (entry) =>
              (entry['parts'] is List ? entry['parts'] as List : const [])
                  .whereType<Map>(),
        )
        .map((part) => part['text'] is String ? part['text'] as String : '')
        .where((text) => text.trim().isNotEmpty)
        .join('\n\n');
  }

  Future<BackendChatResponse> sendChat(
    String message, {
    required String token,
    ReplyTarget? replyTo,
    String? sessionId,
    String? requestId,
    String? voiceReceipt,
  }) async {
    final receipt = voiceReceipt;
    final scoped = sessionId?.trim();
    final scopedRequestId = (scoped == null || scoped.isEmpty)
        ? null
        : (requestId != null && requestId.trim().isNotEmpty
              ? requestId.trim()
              : mintRequestId());
    return BackendChatResponse.fromJson(
      await requestInternal(
        '/mobile/chat',
        token: token,
        method: 'POST',
        sessionId: scoped,
        body: {
          'message': message,
          if (replyTo != null) 'reply_to': replyTo.toJson(),
          if (receipt != null) 'audio_perception_id': receipt,
          if (scopedRequestId != null) 'request_id': scopedRequestId,
        },
        timeout: const Duration(seconds: 120),
        useSharedClient: false,
      ),
    );
  }

  Future<void> acknowledgeChatDelivery(
    MobileDeliveryReceipt receipt, {
    required String token,
    required String sessionId,
    required bool Function() stillCurrent,
  }) async {
    if (sessionId != receipt.sessionId || !stillCurrent()) return;
    await requestInternal(
      '/v1/chat/delivery-receipts',
      token: token,
      method: 'POST',
      sessionId: sessionId,
      body: receipt.toJson(),
      timeout: const Duration(seconds: 8),
      useSharedClient: false,
      canDispatch: stillCurrent,
    );
  }

  Future<BackendChatResponse> uploadFile({
    required PickedUploadFile file,
    required String token,
    String message = '',
    String channel = 'mobile',
    String? sessionId,
    String? requestId,
  }) async {
    return uploadFiles(
      files: [file],
      token: token,
      message: message,
      channel: channel,
      sessionId: sessionId,
      requestId: requestId,
    );
  }

  Future<BackendChatResponse> uploadFiles({
    required List<PickedUploadFile> files,
    required String token,
    String message = '',
    String channel = 'mobile',
    String? sessionId,
    String? requestId,
  }) async {
    if (files.isEmpty) {
      throw const BackendException('没有选择文件');
    }
    final client = transportHttpClientFactory()
      ..connectionTimeout = const Duration(seconds: 8);
    final budget = HttpRequestBudget(client, const Duration(seconds: 180));
    try {
      final endpoint = await budget.wait(
        endpointInternal('/upload/ingest', token: token),
      );
      final request = await budget.open(client.postUrl(endpoint));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final scoped = sessionId?.trim();
      if (scoped != null && scoped.isNotEmpty) {
        request.headers.set(presenceSessionHeader, scoped);
        if (channel == 'mobile') request.headers.set('X-Presence-Tasks', '1');
      }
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

      writeTextField('message', message);
      writeTextField('channel', channel);
      final scopedRequestId = (scoped == null || scoped.isEmpty)
          ? null
          : (requestId != null && requestId.trim().isNotEmpty
                ? requestId.trim()
                : mintRequestId());
      if (scopedRequestId != null) {
        writeTextField('request_id', scopedRequestId);
      }
      for (final file in files) {
        request.add(
          utf8.encode(
            '--$boundary\r\n'
            'Content-Disposition: form-data; name="files"; filename="${BackendTransportCore.multipartEscapeInternal(file.name)}"\r\n'
            'Content-Type: ${_contentTypeForFile(file.name)}\r\n\r\n',
          ),
        );
        request.add(file.bytes);
        request.add(utf8.encode('\r\n'));
      }
      request.add(utf8.encode('--$boundary--\r\n'));

      final response = await budget.wait(request.close());
      final body = await budget.wait(response.transform(utf8.decoder).join());
      if (response.statusCode == 202 ||
          response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw BackendException(
          BackendTransportCore.extractErrorInternal(body, response.statusCode),
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const BackendException('文件上传返回格式不是 JSON object');
      }
      return BackendChatResponse.fromJson(decoded);
    } on HttpRequestCancelled {
      throw const BackendRequestCancelled();
    } on TimeoutException {
      throw const BackendException('文件上传响应超时');
    } on SocketException {
      throw const BackendException('连不上后端：请确认后端已启动，或 adb reverse 已生效');
    } on FormatException {
      throw const BackendException('文件上传返回不是有效 JSON');
    } finally {
      budget.close();
    }
  }

  static String _contentTypeForFile(String filename) {
    final lower = filename.toLowerCase();
    const documentTypes = {
      '.pdf': 'application/pdf',
      '.csv': 'text/csv',
      '.tsv': 'text/tab-separated-values',
      '.xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      '.pptx':
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      '.json': 'application/json',
      '.jsonl': 'application/x-ndjson',
      '.yaml': 'application/yaml',
      '.yml': 'application/yaml',
      '.html': 'text/html',
      '.htm': 'text/html',
      '.xml': 'application/xml',
    };
    for (final entry in documentTypes.entries) {
      if (lower.endsWith(entry.key)) return entry.value;
    }
    if (lower.endsWith('.md')) return 'text/markdown; charset=utf-8';
    if (lower.endsWith('.txt')) return 'text/plain; charset=utf-8';
    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (lower.endsWith('.doc')) return 'application/msword';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    return 'application/octet-stream';
  }
}
