import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import '../models/phone_usage.dart';
import '../models/session_scope.dart';
import 'backend_client.dart';

/// A holder is bound to a single installation credential, origin and role.
/// Only the digest is passed to Android; credentials never enter preferences.
class PhoneUsageBinding {
  PhoneUsageBinding(this.backend, this.token, this.owner, this.character)
    : scope = sha256
          .convert(
            utf8.encode(jsonEncode([backend.baseUrl, owner, character, token])),
          )
          .toString();
  final BackendClient backend;
  final String token, owner, character, scope;
  PresenceSessionGrant? _grant;
  static const channel = MethodChannel('presencekit/phone_usage');

  Future<UsageMap> native(String name, [UsageMap args = const {}]) async {
    final result = await channel
        .invokeMapMethod<String, dynamic>(name, {'scope': scope, ...args})
        .timeout(const Duration(seconds: 8));
    if (result == null) throw const FormatException('empty usage settings');
    return result;
  }

  Future<UsageMap> remote(
    bool Function() live, {
    String method = 'GET',
    UsageMap? body,
  }) async {
    var grant = _grant;
    if (!live()) throw StateError('usage scope changed');
    if (grant == null || grant.isExpired) {
      grant = await backend.createPresenceSession(
        token: token,
        charId: character,
      );
    }
    if (!live() ||
        grant.isExpired ||
        grant.charId != character ||
        grant.domain != 'reality' ||
        grant.ownerId.isEmpty ||
        owner.isNotEmpty && grant.ownerId != owner) {
      throw StateError('invalid usage session');
    }
    _grant = grant;
    try {
      final result = await backend.phoneUsage(
        token: token,
        sessionId: grant.sessionId,
        method: method,
        body: body,
        canDispatch: live,
      );
      if (!live() ||
          result['char_id'] != character ||
          result['version'] != 1 ||
          result['revision'] is! int ||
          result['policy'] is! Map) {
        throw const FormatException('invalid usage response');
      }
      return result;
    } catch (_) {
      _grant = null;
      rethrow;
    }
  }

  int revision = -1, sequence = 0;
  bool pending = false, paused = false, _loaded = false;
  PhoneUsagePolicy policy = const PhoneUsagePolicy();

  Future<void> restore() async {
    if (_loaded) return;
    final raw = (await native('loadState'))['state'];
    if (raw is String && raw.isNotEmpty) {
      final data = jsonDecode(raw) as Map;
      revision = data['revision'] as int;
      sequence = data['sequence'] as int;
      pending = data['pending'] == true;
      paused = data['paused'] == true;
      policy = pending
          ? const PhoneUsagePolicy()
          : PhoneUsagePolicy.from(data['policy'] as Map);
    }
    _loaded = true;
  }

  Future<void> persist() async {
    await native('saveState', {
      'state': jsonEncode({
        'revision': revision,
        'sequence': sequence,
        'policy': policy.json,
        'pending': pending,
        'paused': paused,
      }),
    });
  }

  Future<void> invalidate() async {
    pending = true;
    policy = const PhoneUsagePolicy();
    await persist();
  }

  Future<UsageMap> commit(
    bool Function() live,
    int expected,
    PhoneUsagePolicy desired,
  ) async {
    final result = await remote(
      live,
      method: 'PATCH',
      body: {'revision': expected, 'policy': desired.json},
    );
    if (!desired.matches(result['policy'] as Map)) {
      throw StateError('policy mismatch');
    }
    revision = result['revision'];
    policy = desired;
    pending = false;
    paused = false;
    try {
      await persist();
    } catch (_) {
      pending = true;
      policy = const PhoneUsagePolicy();
      rethrow;
    }
    return result;
  }

  bool agrees(UsageMap data) =>
      revision == data['revision'] && policy.matches(data['policy'] as Map);

  Future<UsageMap> post(bool Function() live, UsageMap summary) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    sequence = now > sequence ? now : sequence + 1;
    final stopping = summary['paused'] == true;
    paused = stopping;
    await persist();
    final result = await remote(
      live,
      method: 'POST',
      body: {'revision': revision, 'sequence': sequence, ...summary},
    );
    if (!agrees(result)) throw StateError('policy changed');
    if (stopping) {
      paused = false;
      await persist();
    }
    return result;
  }
}
