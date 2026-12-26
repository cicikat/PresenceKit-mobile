import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/dream_rpg_controller.dart';
import 'package:presencekit_mobile/controllers/dream_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart'
    show DreamChatResponse, DreamState;
import 'package:presencekit_mobile/models/dream_rpg_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';

class _FakeRpgBackend extends BackendClient {
  _FakeRpgBackend()
    : super(
        baseUrl: 'http://127.0.0.1:8080',
        settingsStore: const AppSettingsStore(),
      );

  RpgStateSnapshot snapshot = const RpgStateSnapshot(
    session: RpgSessionState(
      dreamId: 'rpg_1',
      charId: 'c1',
      scriptId: 's1',
      status: 'active',
      roundStatus: 'idle',
      activeRoundId: 'r1',
      activeBranchId: 'root',
      sceneRevision: 2,
      sessionHealth: 'ok',
    ),
  );

  final List<Map<String, dynamic>> turnBodies = [];
  final List<Map<String, dynamic>> correctionBodies = [];
  final List<BackendException> turnErrors = [];
  bool partialRead = false;
  String turnStatus = 'completed';
  int dreamChatCalls = 0;

  @override
  Future<DreamChatResponse> sendDreamChat(
    String message, {
    required String token,
  }) async {
    dreamChatCalls++;
    throw StateError('RPG must never call /dream/chat');
  }

  @override
  Future<RpgStateSnapshot> loadRpgState({required String token}) async =>
      snapshot;

  @override
  Future<RpgTranscriptPage> loadRpgTranscript({
    required String token,
    required String dreamId,
    String? before,
    int limit = 50,
  }) async => RpgTranscriptPage(
    partialRead: partialRead,
    items: const [
      RpgEntry(
        entryId: 'e1',
        lane: 'character',
        kind: 'character_reply',
        content: '我看见门边有划痕。',
        ts: 1,
        correlationId: 'req1',
      ),
      RpgEntry(
        entryId: 'e2',
        lane: 'kp',
        kind: 'resolution',
        content: '规则说明：观察成功。',
        ts: 2,
        correlationId: 'req1',
      ),
      RpgEntry(
        entryId: 'e3',
        lane: 'shared',
        kind: 'user_action',
        content: '大家停下脚步。',
        ts: 3,
        correlationId: 'req1',
      ),
    ],
    sceneRevision: 2,
    activeBranchId: 'root',
  );

  @override
  Future<RpgTurnResult> submitRpgTurn({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    turnBodies.add(Map<String, dynamic>.from(body));
    if (turnErrors.isNotEmpty) throw turnErrors.removeAt(0);
    return RpgTurnResult(
      dreamId: body['dream_id'] as String,
      roundId: 'r2',
      requestId: body['request_id'] as String,
      status: turnStatus,
      sceneRevision: (body['expected_scene_revision'] as int) + 1,
      entries: [
        RpgEntry(
          entryId: 'e_${body['request_id']}',
          lane: body['lane'] as String,
          kind: 'user_action',
          content: body['message'] as String,
          ts: 4,
          correlationId: body['request_id'] as String,
        ),
      ],
    );
  }

  @override
  Future<RpgCorrectionResult> submitRpgCorrection({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    correctionBodies.add(Map<String, dynamic>.from(body));
    return RpgCorrectionResult(
      dreamId: body['dream_id'] as String,
      requestId: body['request_id'] as String,
      operation: body['operation'] as String,
      sceneRevision: (body['expected_scene_revision'] as int) + 1,
      activeBranchId: 'branch_2',
      idempotent: false,
      entry: RpgEntry(
        entryId: 'corr_1',
        lane: 'shared',
        kind: 'correction',
        content: body['text'] as String,
        ts: 5,
        correlationId: body['request_id'] as String,
      ),
    );
  }
}

void main() {
  test('ordinary dream composer cannot dispatch to RPG', () {
    final b = _FakeRpgBackend();
    final c = DreamController(backend: () => b, token: () => 'token')
      ..state = DreamState.fromJson({
        'status': 'DREAM_ACTIVE',
        'dream_mode': 'rpg',
      });
    addTearDown(c.dispose);
    c.send('误触');
    expect(b.dreamChatCalls, 0);
    expect(c.messages, isEmpty);
  });
  test(
    'network retry keeps original body and leaves later draft intact',
    () async {
      final b = _FakeRpgBackend()
        ..turnErrors.add(const BackendException('timeout'));
      final c = DreamRpgController(backend: () => b, token: () => 'token');
      addTearDown(c.dispose);
      await c.load();
      expect(await c.submitTurn('开门'), isFalse);
      expect(c.currentDraft, '开门');
      c.setDraft('新草稿');
      c.selectLane('kp');
      expect(await c.retryPending(), isTrue);
      expect(b.turnBodies.last, b.turnBodies.first);
      expect(c.characterDraft, '新草稿');
      expect(c.roundFor(c.entries.last), 'r2');
    },
  );

  test('mismatch reloads and discards both stale drafts', () async {
    final b = _FakeRpgBackend()
      ..turnErrors.add(
        const BackendException('changed', code: RpgErrorCodes.dreamIdMismatch),
      );
    final c = DreamRpgController(backend: () => b, token: () => 'token');
    addTearDown(c.dispose);
    await c.load();
    c.setDraft('旧草稿');
    c.selectLane('kp');
    expect(await c.submitTurn('旧问题'), isFalse);
    expect(c.activeLane, 'character');
    expect(c.kpDraft + c.characterDraft, isEmpty);
    expect(c.session, isNotNull);
    expect(c.canRetryPending, isFalse);
    expect(c.noticeCode, RpgErrorCodes.dreamIdMismatch);
  });

  test(
    'partial turn stays visible and partial transcript is read only',
    () async {
      final b = _FakeRpgBackend()..turnStatus = 'partial';
      final c = DreamRpgController(backend: () => b, token: () => 'token');
      addTearDown(c.dispose);
      await c.load();
      expect(await c.submitTurn('敲门'), isTrue);
      expect(c.entries.last.content, '敲门');
      expect(c.noticeCode, 'partial');
      b.partialRead = true;
      await c.load();
      expect(c.entries, isNotEmpty);
      expect(c.isReadOnly, isTrue);
      expect(await c.submitTurn('再敲一次'), isFalse);
    },
  );

  test(
    'lane filtering isolates character and kp while keeping shared',
    () async {
      final backend = _FakeRpgBackend();
      final ctrl = DreamRpgController(backend: () => backend, token: () => 't');
      await ctrl.load();

      final charIds = ctrl.entriesForLane('character').map((e) => e.entryId);
      final kpIds = ctrl.entriesForLane('kp').map((e) => e.entryId);
      expect(charIds, ['e1', 'e3']);
      expect(kpIds, ['e2', 'e3']);
      expect(backend.dreamChatCalls, 0);
      ctrl.dispose();
    },
  );

  test('RPG_ROUND_BUSY retries with exact same request body', () async {
    final backend = _FakeRpgBackend()
      ..turnErrors.add(
        const BackendException(
          RpgErrorCodes.roundBusy,
          statusCode: 409,
          code: RpgErrorCodes.roundBusy,
        ),
      );
    var seq = 0;
    final ctrl = DreamRpgController(
      backend: () => backend,
      token: () => 't',
      busyRetryDelay: Duration.zero,
      requestIdFactory: () => 'req_${++seq}',
    );
    await ctrl.load();

    final ok = await ctrl.submitTurn('检查门锁');
    expect(ok, isTrue);
    expect(backend.turnBodies.length, 2);
    expect(backend.turnBodies[0], backend.turnBodies[1]);
    expect(backend.dreamChatCalls, 0);
    ctrl.dispose();
  });

  test(
    'RPG_REVISION_CONFLICT refreshes and does not silently replay',
    () async {
      final backend = _FakeRpgBackend()
        ..turnErrors.add(
          const BackendException(
            RpgErrorCodes.revisionConflict,
            statusCode: 409,
            code: RpgErrorCodes.revisionConflict,
          ),
        );
      final ctrl = DreamRpgController(backend: () => backend, token: () => 't');
      await ctrl.load();
      ctrl.setDraft('再试一次');

      final ok = await ctrl.submitTurn('再试一次');
      expect(ok, isFalse);
      expect(ctrl.noticeCode, RpgErrorCodes.revisionConflict);
      expect(backend.turnBodies.length, 1);
      expect(ctrl.characterDraft, '再试一次');
      ctrl.dispose();
    },
  );

  test('uncertain session locks read-only and blocks submit', () async {
    final backend = _FakeRpgBackend()
      ..snapshot = const RpgStateSnapshot(
        session: RpgSessionState(
          dreamId: 'rpg_1',
          charId: 'c1',
          status: 'uncertain',
          roundStatus: 'unknown',
          sessionHealth: 'corrupt',
        ),
      );
    final ctrl = DreamRpgController(backend: () => backend, token: () => 't');
    await ctrl.load();

    expect(ctrl.isReadOnly, isTrue);
    expect(await ctrl.submitTurn('试图发言'), isFalse);
    expect(backend.turnBodies, isEmpty);
    ctrl.dispose();
  });

  test('corrections send CAS revision and update branch', () async {
    final backend = _FakeRpgBackend();
    final ctrl = DreamRpgController(backend: () => backend, token: () => 't');
    await ctrl.load();

    final ok = await ctrl.submitCorrection(
      operation: 'branch',
      targetRoundId: 'r1',
      text: '换个方向检查',
    );
    expect(ok, isTrue);
    expect(backend.correctionBodies.single['expected_scene_revision'], 2);
    expect(ctrl.session!.activeBranchId, 'branch_2');
    expect(ctrl.session!.sceneRevision, 3);
    ctrl.dispose();
  });
}
