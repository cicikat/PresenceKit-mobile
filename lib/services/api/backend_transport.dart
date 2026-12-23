import '../../models/backend_exception.dart';
import '../../models/error_contract.dart';
export '../../models/backend_exception.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../models/session_scope.dart';
import '../app_settings_store.dart';
import '../http_request_budget.dart';

/// Public name for the scoped presence-session header (was the library
/// private `_presenceSessionHeader` in backend_client.dart; renamed when
/// the transport core moved into its own library in Phase 1).
const presenceSessionHeader = 'X-Presence-Session';

String mintRequestId() {
  final random = Random.secure();
  return 'req_${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

/// Transport core for [BackendClient]: connection fields, the shared
/// request pipeline and error mapping. Domain endpoints live in the
/// `Backend*Api` mixins under `lib/services/api/` and are mixed into
/// `BackendClient`, which keeps its original public API.
abstract class BackendTransportCore {
  BackendTransportCore({
    required this.baseUrl,
    required this.settingsStore,
    @visibleForTesting HttpClient Function()? httpClientFactory,
    @visibleForTesting DateTime Function()? now,
  }) : transportHttpClientFactory = httpClientFactory ?? HttpClient.new,
       transportNow = now ?? DateTime.now;

  final String baseUrl;
  final AppSettingsStore settingsStore;
  final HttpClient Function() transportHttpClientFactory;
  final DateTime Function() transportNow;
  final Set<HttpRequestBudget> transportMobileReceives = {};
  final Set<HttpClient> transportMobileUpgrades = {};
  HttpClient? transportSharedClient;
  final Map<String, bool> transportAllowedOriginCache = {};

  Future<Uri> endpointInternal(String path, {required String token}) async {
    if (token.trim().isEmpty) {
      throw const BackendException('Please enter an access credential first');
    }
    if (!await isAllowedBaseUrlInternal(baseUrl)) {
      throw const BackendException('Backend origin is not trusted');
    }
    return Uri.parse('$baseUrl$path');
  }

  void resetConnectionPool() {
    final existing = transportSharedClient;
    transportSharedClient = null;
    existing?.close(force: true);
  }

  HttpClient newClientInternal({bool shared = true}) {
    if (shared && transportHttpClientFactory == HttpClient.new) {
      transportSharedClient ??= transportHttpClientFactory()
        ..connectionTimeout = const Duration(seconds: 10)
        ..idleTimeout = const Duration(seconds: 30);
      return transportSharedClient!;
    }
    return transportHttpClientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
  }

  Future<bool> isAllowedBaseUrlInternal(String baseUrl) async {
    final cached = transportAllowedOriginCache[baseUrl];
    if (cached != null) return cached;
    final allowed = await settingsStore.isAllowedBaseUrl(baseUrl);
    if (allowed) transportAllowedOriginCache[baseUrl] = true;
    return allowed;
  }

  Future<Map<String, dynamic>> requestInternal(
    String path, {
    required String token,
    String method = 'GET',
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 20),
    bool expectJson = true,
    String? sessionId,
    bool useSharedClient = true,
    bool Function()? canDispatch,
  }) async {
    final client = newClientInternal(shared: useSharedClient);
    final shared = identical(client, transportSharedClient);
    final budget = HttpRequestBudget(client, timeout, closeClient: !shared);
    final receiving =
        path.startsWith('/mobile/poll') ||
        path.startsWith('/mobile/history') ||
        path == '/mobile/realtime' ||
        path == '/mobile/activate' ||
        path == '/mobile/ack';
    if (receiving) transportMobileReceives.add(budget);
    try {
      final endpoint = await budget.wait(endpointInternal(path, token: token));
      final request = switch (method) {
        'PUT' => await budget.open(client.putUrl(endpoint)),
        'PATCH' => await budget.open(client.patchUrl(endpoint)),
        'POST' => await budget.open(client.postUrl(endpoint)),
        'DELETE' => await budget.open(client.deleteUrl(endpoint)),
        _ => await budget.open(client.getUrl(endpoint)),
      };
      if (canDispatch != null && !canDispatch()) {
        request.done.ignore();
        request.abort();
        throw const BackendRequestCancelled();
      }
      request.followRedirects = false;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final scoped = sessionId?.trim();
      if (scoped != null && scoped.isNotEmpty) {
        request.headers.set(presenceSessionHeader, scoped);
        if (path == '/mobile/chat' && method == 'POST') {
          request.headers.set('X-Presence-Tasks', '1');
        }
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await budget.wait(request.close());
      final responseBody = await budget.wait(
        response.transform(utf8.decoder).join(),
      );
      if (response.statusCode == 202 ||
          response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw parseBackendExceptionInternal(
          responseBody,
          response.statusCode,
          retryAfter: selectRetryAfterHeaderInternal(
            response.headers['retry-after'],
          ),
        );
      }
      if (!expectJson) return const {};
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw const BackendException('后端返回格式不是 JSON object');
      }
      return decoded;
    } on HttpRequestCancelled {
      throw const BackendRequestCancelled();
    } on TimeoutException {
      if (shared) resetConnectionPool();
      throw const BackendException('后端响应超时');
    } on SocketException {
      if (shared) resetConnectionPool();
      throw const BackendException('连不上后端：请确认后端已启动，或 adb reverse 已生效');
    } on FormatException {
      throw const BackendException('后端返回不是有效 JSON');
    } finally {
      transportMobileReceives.remove(budget);
      budget.close();
    }
  }

  static String charQueryInternal(String? characterId) {
    final charId = SessionScope.normalize(characterId);
    if (charId == null) return '';
    return '?${Uri(queryParameters: {'char_id': charId}).query}';
  }

  /// Select a single Retry-After header value from [HttpHeaders] values.
  /// HTTP Retry-After is single-valued; unlike [HttpHeaders.value], this
  /// tolerates repeated headers (either multi-element lists or comma-joined
  /// delay-seconds values from dart:io's HttpClient) by taking the first
  /// non-empty entry instead of throwing [HttpException].
  static String? selectRetryAfterHeaderInternal(List<String>? values) {
    if (values == null) return null;
    for (final value in values) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) continue;
      final commaIndex = trimmed.indexOf(',');
      if (commaIndex > 0) {
        final first = trimmed.substring(0, commaIndex).trim();
        if (double.tryParse(first) != null) return first;
      }
      return trimmed;
    }
    return null;
  }

  /// Parse an error response body into a [BackendException] that keeps the
  /// structured contract fields (E0-05). The user-facing message still comes
  /// from [extractErrorInternal] so existing copy/behaviour is preserved,
  /// but a structured safe message wins over the generic status text, and a
  /// Map detail is never stringified into the message any more.
  static BackendException parseBackendExceptionInternal(
    String body,
    int statusCode, {
    String? retryAfter,
  }) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      decoded = null;
    }
    final parsed = parseErrorContract(
      decoded,
      httpStatus: statusCode,
      headers: retryAfter == null ? const {} : {'retry-after': retryAfter},
    );
    var message = extractErrorInternal(body, statusCode);
    final isEnvelope = decoded is Map && decoded['error'] is Map;
    if (isEnvelope && parsed.message.isNotEmpty) {
      message = parsed.message;
    }
    return BackendException.fromParsed(
      parsed,
      message: message,
      statusCode: statusCode,
    );
  }

  static String extractErrorInternal(String body, int statusCode) {
    String? detail;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] is String) {
        detail = decoded['detail'] as String;
      } else if (decoded is Map &&
          decoded['detail'] is Map &&
          decoded['detail']['message'] is String) {
        detail = decoded['detail']['message'] as String;
      } else if (decoded is Map && decoded['error'] is String) {
        detail = decoded['error'] as String;
      } else if (decoded is Map &&
          decoded['error'] is Map &&
          decoded['error']['message'] is String) {
        detail = decoded['error']['message'] as String;
      }
    } catch (_) {
      // Fall through to the status-based messages below.
    }
    if (isSessionScopeCodeInternal(detail)) return detail!;
    switch (statusCode) {
      case 401:
        return 'token 无效，请检查系统设置里的 token';
      case 403:
        return 'token 权限不足：${detail ?? "HTTP 403"}';
      case 429:
        return '认证失败过多，来源已被临时限制，稍后再试';
      default:
        return detail ?? 'HTTP $statusCode';
    }
  }

  static bool isSessionScopeCodeInternal(String? detail) {
    switch (detail) {
      case 'session_not_found':
      case 'character_not_authorized':
      case 'character_revoked':
      case 'character_unavailable':
      case 'request_payload_conflict':
      case 'in_flight':
      case 'execution_outcome_unknown':
      case 'session_scope_required':
      case 'session_domain_unsupported':
      case 'invalid_session_request':
      case 'invalid_request_id':
      case 'owner_scope_unavailable':
        return true;
      default:
        return false;
    }
  }

  static String multipartEscapeInternal(String value) {
    return value.replaceAll('\\', '\\\\').replaceAll('"', r'\"');
  }
}
