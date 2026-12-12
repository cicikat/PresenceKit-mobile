import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/app_models.dart';
import '../../models/chat_artifact.dart';
import '../../models/session_scope.dart';
import '../../services/backend_client.dart';

import 'chat_runtime_state.dart';

class ChatMedia {
  ChatMedia(this.runtime);
  final ChatRuntimeState runtime;

  Future<String> loadReasoning(String turnId) async {
    final generation = runtime.session.generation;
    final scope = internalCaptureScope(generation);
    return internalWithLiveGrant(
      scope: scope,
      generation: generation,
      call: (grant) => runtime.backend().loadTurnReasoning(
        turnId,
        token: runtime.accessToken!,
        sessionId: grant.sessionId,
      ),
    );
  }

  String internalMediaCacheKey(String digest) {
    final scope = internalCaptureScope(runtime.session.generation);
    return '${scope.mediaCachePrefix}|$digest';
  }

  SessionScope internalCaptureScope(int generation) => SessionScope(
    origin: runtime.deliveryOrigin(),
    owner: runtime.deliveryOwner(),
    charId: runtime.deliveryCharId(),
    generation: generation,
  );

  Future<Uint8List?> loadCanonicalMedia(ChatMediaRef ref) {
    final digest = (ref.sha256 ?? '').trim().toLowerCase();
    if (digest.isEmpty ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest) ||
        ref.availability == 'unavailable') {
      return Future<Uint8List?>.value(null);
    }
    final key = internalMediaCacheKey(digest);
    final cached = runtime.canonicalMedia[key];
    if (cached != null) return Future<Uint8List?>.value(cached);
    final inflight = runtime.canonicalMediaInflight[key];
    if (inflight != null) return inflight;
    final token = runtime.accessToken;
    if (token == null) return Future<Uint8List?>.value(null);
    final scope = internalCaptureScope(runtime.session.generation);
    final pending = internalDownloadCanonicalMedia(digest, token, key, scope);
    runtime.canonicalMediaInflight[key] = pending;
    return pending;
  }

  Future<Uint8List?> internalDownloadCanonicalMedia(
    String digest,
    String token,
    String key,
    SessionScope scope,
  ) async {
    try {
      final bytes = await internalWithLiveGrant(
        scope: scope,
        generation: scope.generation,
        call: (grant) => runtime.backend().downloadChatMedia(
          digest,
          token: token,
          sessionId: grant.sessionId,
        ),
      );
      if (bytes.isEmpty) return null;
      if (!scope.matchesLive(
        generation: runtime.session.generation,
        origin: runtime.deliveryOrigin(),
        owner: runtime.deliveryOwner(),
        charId: runtime.deliveryCharId(),
      )) {
        return null;
      }
      if (runtime.canonicalMedia.length >=
          ChatRuntimeState.canonicalMediaCacheLimit) {
        runtime.canonicalMedia.remove(runtime.canonicalMedia.keys.first);
      }
      runtime.canonicalMedia[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    } finally {
      runtime.canonicalMediaInflight.remove(key);
    }
  }

  Future<Uint8List> fetchArtifactBytes(
    ChatArtifact artifact, {
    void Function(int received, int? total)? onProgress,
  }) async {
    if (artifact.size > artifact.fetchLimit) {
      throw const BackendException('文件超过手机读取上限');
    }
    final token = runtime.accessToken;
    if (token == null) throw const BackendException('尚未连接后端');
    final scope = internalCaptureScope(runtime.session.generation);
    return internalWithLiveGrant(
      scope: scope,
      generation: scope.generation,
      call: (grant) => runtime.backend().downloadChatArtifact(
        artifact.downloadPath,
        maxBytes: artifact.fetchLimit,
        token: token,
        sessionId: grant.sessionId,
        onProgress: onProgress,
      ),
    );
  }

  void internalBindUserTurn(int id, String? turnId) {
    for (final list in [runtime.sent, runtime.history]) {
      final index = list.indexWhere((m) => m.id == id);
      if (index >= 0) list[index] = list[index].copyWith(turnId: turnId);
    }
  }

  bool internalScopeStillLive(int generation, SessionScope scope) {
    return !runtime.session.isStale(generation) &&
        scope.matchesLive(
          generation: runtime.session.generation,
          origin: runtime.deliveryOrigin(),
          owner: runtime.deliveryOwner(),
          charId: runtime.deliveryCharId(),
        );
  }

  Future<PresenceSessionGrant> internalRequirePresenceGrant({
    bool force = false,
  }) async {
    final charId = SessionScope.normalize(runtime.deliveryCharId());
    if (charId == null) {
      throw const BackendException('character_unavailable');
    }
    final resolver = runtime.resolvePresenceSession;
    if (resolver == null) {
      throw const SessionScopeUnsupportedException();
    }
    var grant = await resolver(charId: charId, force: force);
    if (grant == null &&
        !force &&
        SessionScope.normalize(runtime.presenceBindError?.call()) ==
            'session_not_found') {
      grant = await resolver(charId: charId, force: true);
    }
    if (grant != null) return grant;
    final bindError = SessionScope.normalize(runtime.presenceBindError?.call());
    throw BackendException(bindError ?? 'session_scope_unsupported');
  }

  Future<T> internalWithLiveGrant<T>({
    required SessionScope scope,
    required int generation,
    required Future<T> Function(PresenceSessionGrant grant) call,
  }) async {
    Future<T> invoke(PresenceSessionGrant grant) {
      if (!internalScopeStillLive(generation, scope)) {
        return Future<T>.error(const BackendException('session_scope_stale'));
      }
      return call(grant);
    }

    final grant = await internalRequirePresenceGrant();
    return invoke(grant);
  }
}
