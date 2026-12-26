import '../../models/dream_rpg_models.dart';
import 'backend_transport.dart';

/// Domain endpoints for the RPG Dream mode. Never falls back to `/dream/chat`.
mixin BackendDreamRpgApi on BackendTransportCore {
  Future<RpgStateSnapshot> loadRpgState({required String token}) async {
    return RpgStateSnapshot.fromJson(
      await requestInternal('/dream/rpg/state', token: token),
    );
  }

  Future<RpgTranscriptPage> loadRpgTranscript({
    required String token,
    required String dreamId,
    String? before,
    int limit = 50,
  }) async {
    final query = Uri(
      queryParameters: {
        'dream_id': dreamId,
        if (before != null && before.isNotEmpty) 'before': before,
        'limit': '$limit',
      },
    ).query;
    return RpgTranscriptPage.fromJson(
      await requestInternal('/dream/rpg/transcript?$query', token: token),
    );
  }

  Future<RpgTurnResult> submitRpgTurn({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    return RpgTurnResult.fromJson(
      await requestInternal(
        '/dream/rpg/turn',
        token: token,
        method: 'POST',
        body: body,
        timeout: const Duration(seconds: 120),
      ),
    );
  }

  Future<RpgCorrectionResult> submitRpgCorrection({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    return RpgCorrectionResult.fromJson(
      await requestInternal(
        '/dream/rpg/corrections',
        token: token,
        method: 'POST',
        body: body,
        timeout: const Duration(seconds: 60),
      ),
    );
  }
}
