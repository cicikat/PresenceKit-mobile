import 'session_scope.dart';

/// Optional v1 proof carried by the final HTTP response only.
final class MobileDeliveryReceipt {
  const MobileDeliveryReceipt._({
    required this.sessionId,
    required this.charId,
    required this.turnId,
    required this.requestId,
    required this.expiresAt,
    required this.proof,
  });

  final String sessionId;
  final String charId;
  final String turnId;
  final String requestId;
  final int expiresAt;
  final String proof;

  static final _proofPattern = RegExp(r'^[0-9a-f]{64}$');

  static MobileDeliveryReceipt? fromFinalResponse(Map<String, dynamic> json) {
    final raw = json['delivery_receipt'];
    final session = json['session_id'];
    final reply = json['reply'];
    final state = json['state'];
    final status = json['status'];
    if (raw is! Map<String, dynamic> ||
        raw.length != 7 ||
        raw['v'] is! int ||
        raw['v'] != 1 ||
        raw['channel'] != 'mobile' ||
        json['domain'] != 'reality' ||
        json['critical_written'] != true ||
        (state != null && state != 'completed') ||
        (status != null && status != 'completed') ||
        reply is! String ||
        reply.trim().isEmpty ||
        session is! String ||
        session.isEmpty) {
      return null;
    }
    final charId = raw['char_id'];
    final turnId = raw['turn_id'];
    final requestId = raw['request_id'];
    final expires = raw['expires_at'];
    final proof = raw['proof'];
    if (charId is! String ||
        charId.isEmpty ||
        charId != json['char_id'] ||
        turnId is! String ||
        turnId.isEmpty ||
        turnId != json['turn_id'] ||
        requestId is! String ||
        requestId.isEmpty ||
        requestId != json['request_id'] ||
        expires is! int ||
        expires <= 0 ||
        proof is! String ||
        proof.length != 64 ||
        !_proofPattern.hasMatch(proof)) {
      return null;
    }
    return MobileDeliveryReceipt._(
      sessionId: session,
      charId: charId,
      turnId: turnId,
      requestId: requestId,
      expiresAt: expires,
      proof: proof,
    );
  }

  bool matches(PresenceSessionGrant grant, String request, String? turn) =>
      sessionId == grant.sessionId &&
      charId == grant.charId &&
      grant.domain == 'reality' &&
      requestId == request &&
      turnId == turn &&
      !grant.isExpired &&
      DateTime.now().millisecondsSinceEpoch ~/ 1000 < expiresAt;

  // The session identity is supplied by the request header, not the body.
  Map<String, dynamic> toJson() => {
    'v': 1,
    'channel': 'mobile',
    'char_id': charId,
    'turn_id': turnId,
    'request_id': requestId,
    'expires_at': expiresAt,
    'proof': proof,
  };
}
