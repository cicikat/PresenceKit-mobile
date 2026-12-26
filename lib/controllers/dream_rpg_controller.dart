import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/dream_rpg_models.dart';
import '../services/backend_client.dart';

/// Isolated state machine for an active RPG Dream session.
///
/// Guarantees:
/// - Never calls `/dream/chat` or normal chat endpoints.
/// - Reuses the exact request body on retries for the same submission.
/// - Enforces read-only recovery state when `session_health != "ok"`.
/// - Branches strictly on `BackendException.code`, never localized messages.
class DreamRpgController extends ChangeNotifier {
  DreamRpgController({
    required BackendClient Function() backend,
    required String? Function() token,
    Duration busyRetryDelay = const Duration(milliseconds: 600),
    String Function()? requestIdFactory,
  }) : _backend = backend,
       _token = token,
       _busyRetryDelay = busyRetryDelay,
       _requestIdFactory = requestIdFactory ?? _defaultRequestId;

  final BackendClient Function() _backend;
  final String? Function() _token;
  final Duration _busyRetryDelay;
  final String Function() _requestIdFactory;

  RpgSessionState? session;
  Map<String, String> scene = const {};
  final List<RpgEntry> entries = [];
  String activeLane = 'character';
  String? nextBefore;
  bool hasMore = false;
  bool partialRead = false;
  bool loading = false;
  bool loadingMore = false;
  bool submitting = false;
  bool readOnlyLocked = false;
  String? noticeCode;
  String? lastPartialError;

  String characterDraft = '';
  String kpDraft = '';
  Map<String, dynamic>? _pendingRetryBody;

  bool _disposed = false;
  int _generation = 0;

  static int _idCounter = 0;
  static String _defaultRequestId() {
    _idCounter++;
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    return 'rpg_${ts}_$_idCounter';
  }

  String? get _accessToken {
    final value = _token()?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  bool get isReadOnly =>
      readOnlyLocked || session == null || session!.isReadOnly;

  final _roundByRequest = <String, String>{};
  String? roundFor(RpgEntry entry) => _roundByRequest[entry.correlationId];
  bool get busy => loading || loadingMore || submitting;
  bool get canRetryPending => _pendingRetryBody != null && !busy && !isReadOnly;
  Future<bool> retryPending() async {
    final body = _pendingRetryBody;
    if (!canRetryPending ||
        body == null ||
        body['dream_id'] != session?.dreamId) {
      return false;
    }
    return _dispatch(body);
  }

  String get currentDraft => activeLane == 'kp' ? kpDraft : characterDraft;

  void setDraft(String value) {
    if (activeLane == 'kp') {
      kpDraft = value;
    } else {
      characterDraft = value;
    }
  }

  void selectLane(String lane) {
    if (lane != 'character' && lane != 'kp') return;
    if (activeLane == lane) return;
    activeLane = lane;
    notifyListeners();
  }

  List<RpgEntry> entriesForLane(String lane) => entries
      .where((entry) => entry.lane == lane || entry.lane == 'shared')
      .toList(growable: false);

  bool _live(int generation) => !_disposed && generation == _generation;

  Future<void> load({bool reset = true}) async {
    final token = _accessToken;
    if (token == null || busy || _disposed) return;
    final generation = _generation;
    loading = true;
    noticeCode = null;
    if (reset) lastPartialError = null;
    notifyListeners();
    try {
      final snapshot = await _backend().loadRpgState(token: token);
      if (!_live(generation)) return;
      if (session != null &&
          (session?.dreamId != snapshot.session?.dreamId ||
              session?.charId != snapshot.session?.charId)) {
        _resetLocalState();
      }
      session = snapshot.session;
      scene = snapshot.scene;
      readOnlyLocked = true;
      if (session == null || session!.dreamId.isEmpty) {
        entries.clear();
        nextBefore = null;
        hasMore = false;
        partialRead = false;
        noticeCode = RpgErrorCodes.notActive;
        return;
      }
      final page = await _backend().loadRpgTranscript(
        token: token,
        dreamId: session!.dreamId,
      );
      if (!_live(generation)) return;
      entries
        ..clear()
        ..addAll(page.items);
      nextBefore = page.nextBefore;
      hasMore = page.hasMore;
      partialRead = page.partialRead;
      readOnlyLocked = partialRead || session!.isReadOnly;
    } on BackendException catch (e) {
      if (!_live(generation)) return;
      readOnlyLocked = true;
      if (e.code == RpgErrorCodes.dreamIdMismatch) {
        _resetLocalState();
        noticeCode = RpgErrorCodes.dreamIdMismatch;
      } else if (e.code == RpgErrorCodes.sessionUncertain) {
        readOnlyLocked = true;
        noticeCode = RpgErrorCodes.sessionUncertain;
      } else {
        noticeCode = e.code ?? 'load_failed';
      }
    } catch (_) {
      if (_live(generation)) {
        readOnlyLocked = true;
        noticeCode = 'load_failed';
      }
    } finally {
      if (_live(generation)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadEarlier() async {
    var reload = false;
    final token = _accessToken;
    final dreamId = session?.dreamId;
    if (token == null ||
        dreamId == null ||
        !hasMore ||
        nextBefore == null ||
        busy ||
        _disposed) {
      return;
    }
    final generation = _generation;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _backend().loadRpgTranscript(
        token: token,
        dreamId: dreamId,
        before: nextBefore,
      );
      if (!_live(generation)) return;
      final existing = entries.map((e) => e.entryId).toSet();
      final older = page.items.where((e) => existing.add(e.entryId)).toList();
      entries.addAll(older);
      entries.sort((a, b) => a.ts.compareTo(b.ts));
      nextBefore = page.nextBefore;
      hasMore = page.hasMore && nextBefore != null && older.isNotEmpty;
      partialRead = partialRead || page.partialRead;
      if (partialRead) readOnlyLocked = true;
    } on BackendException catch (e) {
      if (!_live(generation)) return;
      noticeCode = e.code ?? 'load_failed';
      if (e.code == RpgErrorCodes.sessionUncertain) readOnlyLocked = true;
      if (e.code == RpgErrorCodes.dreamIdMismatch) {
        _resetLocalState();
        reload = true;
      }
    } catch (_) {
      if (_live(generation)) noticeCode = 'load_failed';
    } finally {
      if (_live(generation)) {
        loadingMore = false;
        if (reload) await load();
        notifyListeners();
      }
    }
  }

  Future<bool> submitTurn(String message, {bool isRetry = false}) async {
    if (isRetry) return retryPending();
    final text = message.trim();
    if (text.isEmpty || busy || isReadOnly || _disposed) return false;
    setDraft(text);
    final pending = _pendingRetryBody;
    if (pending?['message'] == text && pending?['lane'] == activeLane) {
      return retryPending();
    }
    return _dispatch({
      'dream_id': session!.dreamId,
      'request_id': _requestIdFactory(),
      'lane': activeLane,
      'message': text,
      'expected_scene_revision': session!.sceneRevision,
    });
  }

  Future<bool> submitCorrection({
    required String operation,
    required String targetRoundId,
    required String text,
    String reason = '',
  }) async {
    if (busy ||
        isReadOnly ||
        _disposed ||
        targetRoundId.trim().isEmpty ||
        !const {'clarify', 'retcon', 'branch'}.contains(operation)) {
      return false;
    }
    return _dispatch({
      'dream_id': session!.dreamId,
      'request_id': _requestIdFactory(),
      'operation': operation,
      'target_round_id': targetRoundId,
      'text': text.trim(),
      'reason': reason.trim(),
      'expected_scene_revision': session!.sceneRevision,
    });
  }

  Future<bool> _dispatch(Map<String, dynamic> body) async {
    final token = _accessToken;
    final current = session;
    if (token == null || current == null || _disposed) return false;
    final generation = _generation;
    final backend = _backend();
    final correction = body.containsKey('operation');
    submitting = true;
    _pendingRetryBody = body;
    noticeCode = null;
    lastPartialError = null;
    notifyListeners();
    String? reloadCode;
    try {
      for (var attempt = 0; ; attempt++) {
        try {
          if (correction) {
            final result = await backend.submitRpgCorrection(
              token: token,
              body: body,
            );
            if (!_live(generation)) return false;
            _pendingRetryBody = null;
            _mergeEntries([result.entry]);
            session = current.updated(
              revision: result.sceneRevision,
              branch: result.activeBranchId,
            );
          } else {
            final result = await backend.submitRpgTurn(
              token: token,
              body: body,
            );
            if (!_live(generation)) return false;
            _pendingRetryBody = null;
            _mergeEntries(result.entries);
            if (result.status != 'completed' && result.status != 'partial') {
              noticeCode = result.error ?? 'turn_failed';
              if (noticeCode == RpgErrorCodes.sessionUncertain) {
                readOnlyLocked = true;
              }
              return false;
            }
            _roundByRequest[result.requestId] = result.roundId;
            session = current.updated(
              revision: result.sceneRevision,
              round: result.roundId,
              roundStatus: result.status,
            );
            if (body['lane'] == 'kp') {
              if (kpDraft.trim() == body['message']) kpDraft = '';
            } else if (characterDraft.trim() == body['message']) {
              characterDraft = '';
            }
            if (result.status == 'partial') {
              lastPartialError =
                  result.error ?? RpgErrorCodes.characterGenerationFailed;
              noticeCode = 'partial';
            }
          }
          unawaited(_refreshScene(backend, token, generation, session!));
          return true;
        } on BackendException catch (e) {
          if (!_live(generation)) return false;
          final code = e.code;
          if (code == RpgErrorCodes.roundBusy && attempt == 0) {
            await Future<void>.delayed(_busyRetryDelay);
            if (!_live(generation)) return false;
            continue;
          }
          if (code != RpgErrorCodes.roundBusy &&
              (code?.startsWith('RPG_') == true || e.retryable == false)) {
            _pendingRetryBody = null;
          }
          if (code == RpgErrorCodes.dreamIdMismatch ||
              code == RpgErrorCodes.revisionConflict) {
            if (code == RpgErrorCodes.dreamIdMismatch) _resetLocalState();
            reloadCode = code;
          }
          if (code == RpgErrorCodes.sessionUncertain) readOnlyLocked = true;
          noticeCode = code ?? 'submit_failed';
          return false;
        }
      }
    } catch (_) {
      if (_live(generation)) noticeCode = 'submit_failed';
      return false;
    } finally {
      if (_live(generation)) {
        submitting = false;
        if (reloadCode != null) {
          readOnlyLocked = true;
          await load(reset: false);
          if (_live(generation) && noticeCode == null) noticeCode = reloadCode;
        }
        notifyListeners();
      }
    }
  }

  Future<void> _refreshScene(
    BackendClient backend,
    String token,
    int generation,
    RpgSessionState expected,
  ) async {
    try {
      final snap = await backend.loadRpgState(token: token);
      if (!_live(generation) ||
          !identical(expected, session) ||
          snap.session?.dreamId != expected.dreamId) {
        return;
      }
      if (snap.session!.isReadOnly) readOnlyLocked = true;
      if (snap.session!.sceneRevision == expected.sceneRevision) {
        scene = snap.scene;
      }
      notifyListeners();
    } catch (_) {
      // A missing summary must never replay an accepted action.
    }
  }

  void _mergeEntries(List<RpgEntry> incoming) {
    final seen = entries.map((e) => e.entryId).toSet();
    for (final item in incoming) {
      if (item.entryId.isEmpty || seen.add(item.entryId)) {
        entries.add(item);
      }
    }
  }

  void _resetLocalState() {
    entries.clear();
    _roundByRequest.clear();
    characterDraft = kpDraft = '';
    activeLane = 'character';
    lastPartialError = null;
    session = null;
    scene = const {};
    nextBefore = null;
    hasMore = false;
    partialRead = false;
    _pendingRetryBody = null;
    readOnlyLocked = false;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
