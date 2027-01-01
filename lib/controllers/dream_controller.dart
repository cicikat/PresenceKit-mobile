import 'dart:async';

import '../models/app_models.dart';
import 'dream_reveal.dart';
import 'dream_rpg_controller.dart';
import '../services/backend_client.dart';

import 'dream_library_controller.dart';

class DreamController extends DreamLibraryController with DreamReveal {
  DreamController({required super.backend, required super.token, super.charId});

  Timer? _initiativeTimer;
  Future<Map<String, dynamic>> previewSession(Map<String, dynamic> values) =>
      backend().previewDream(accessToken!, {
        'char_id': charId(),
        'dream_mode': selectedMode,
        'session_choices': values,
        if (selectedMode == 'scenario' || selectedMode == 'rpg')
          'script_id': selectedScriptId,
        if (selectedMode == 'scenario')
          'scenario_graph_version': selectedStory?.graphVersion,
      });

  Future<void> retryOpening() async {
    final token = accessToken;
    final id = state?.dreamId;
    if (token == null || id == null) return;
    try {
      await backend().retryDreamOpening(token, id);
      if (state?.dreamId == id) await _readState();
    } catch (_) {
      if (!disposed && state?.dreamId == id) {
        error = '开场暂时不可用，可以继续输入';
        notifyListeners();
      }
    }
  }

  int _readEpoch = 0;
  bool _localLegacy = false;
  bool _refreshRequired = false;
  bool handoffChanged = false;
  bool handoffReadOnly = false;

  void _invalidateRead() {
    _readEpoch++;
    loadingState = false;
  }

  void _acceptState(DreamState loaded, {required bool justEntered}) {
    final previous = state;
    final same =
        previous?.dreamId == loaded.dreamId &&
        previous?.dreamMode == loaded.dreamMode;
    final snapshot = loaded.handoff;
    final oldRevision = previous?.handoff?.revision;
    if (same &&
        snapshot != null &&
        oldRevision != null &&
        snapshot.revision < oldRevision) {
      return;
    }
    if (!same) {
      messages.clear();
      composerDraft = null;
      composerDraftRevision++;
      handoffChanged = false;
      sceneNotice = null;
    }
    _localLegacy =
        !loaded.handoffOffered && (justEntered || (same && _localLegacy));
    handoffReadOnly =
        loaded.isActive &&
        (!const {'sandbox', 'scenario', 'mirror'}.contains(loaded.dreamMode) ||
            (snapshot == null && !_localLegacy));
    if (snapshot != null &&
        (!same || snapshot.revision != oldRevision || _refreshRequired)) {
      messages
        ..clear()
        ..addAll(snapshot.messages);
    }
    state = loaded;
    _refreshRequired = false;
  }

  bool loadingState = false;
  bool entering = false;
  bool sending = false;
  bool sceneCardBusy = false;
  bool paceBusy = false;
  bool transitioning = false;
  bool transitionFailed = false;
  String? composerDraft;
  int composerDraftRevision = 0;
  bool get closing => state?.status == 'DREAM_CLOSING';
  bool get waitingForChoice => state?.status == 'DREAM_EXIT_REQUESTED';
  bool get hasSession => state?.isActive == true || closing;

  /// Creates an isolated RPG controller bound to the same node and token.
  DreamRpgController createRpgController() =>
      DreamRpgController(backend: backend, token: () => accessToken);

  void fillComposer(String text) {
    final value = text.trim();
    if (value.isEmpty) return;
    composerDraft = value;
    composerDraftRevision++;
    sceneNotice = null;
    notifyListeners();
  }

  Future<void> submitSceneChoice(DreamSceneChoice choice) async {
    final card = state?.sceneCard;
    if (choice.action == 'fill') {
      fillComposer(choice.text.isNotEmpty ? choice.text : choice.label);
      return;
    }
    final token = accessToken;
    if (state?.dreamMode == 'rpg' ||
        card == null ||
        !card.canSubmit ||
        token == null ||
        sending ||
        sceneCardBusy ||
        transitioning ||
        state?.status != 'DREAM_ACTIVE') {
      return;
    }
    await _runSceneChoice(
      choiceId: choice.id,
      card: card,
      token: token,
      userEcho: choice.action == 'send' ? choice.text : null,
    );
  }

  Future<void> saveSceneCheckpoint() async {
    final card = state?.sceneCard;
    final token = accessToken;
    if (state?.dreamMode == 'rpg' ||
        card == null ||
        !card.canSave ||
        !card.canSubmit ||
        token == null ||
        sending ||
        sceneCardBusy ||
        transitioning ||
        state?.status != 'DREAM_ACTIVE') {
      return;
    }
    await _runSceneChoice(choiceId: 'save', card: card, token: token);
  }

  Future<void> _runSceneChoice({
    required String choiceId,
    required DreamSceneCard card,
    required String token,
    String? userEcho,
  }) async {
    final generation = bookGeneration;
    if (handoffReadOnly || paceBusy) return;
    _invalidateRead();
    sceneCardBusy = true;
    sending = userEcho != null && userEcho.trim().isNotEmpty;
    sceneNotice = null;
    error = null;
    if (sending) {
      messages.add(
        ChatMessage(role: 'you', text: userEcho!.trim(), time: dreamTimeLabel()),
      );
    }
    notifyListeners();
    scrollDreamToBottom();
    try {
      final response = await backend().submitDreamChoice(
        token: token,
        dreamId: card.dreamId!,
        choiceId: choiceId,
        choiceToken: card.token!,
        turn: card.turn,
      );
      if (!isLive(generation)) return;
      await appendDreamResponse(response, generation);
      if (!isLive(generation)) return;
      if (response.exitAccepted ||
          response.forceExited ||
          response.sceneCard == null ||
          state?.handoff != null) {
        await _readState();
      }
      scrollDreamToBottom();
    } on BackendException catch (e) {
      if (!isLive(generation)) return;
      if (e.statusCode == 409) {
        sceneNotice = 'expired';
        _refreshRequired = true;
        await _readState();
      } else {
        error = e.message;
      }
    } catch (e) {
      if (isLive(generation)) error = e.toString();
    } finally {
      if (isLive(generation)) {
        sceneCardBusy = false;
        sending = false;
        notifyListeners();
      }
    }
  }

  Future<void> changePace({required String mode, required bool paused}) async {
    final current = state;
    final pace = current?.scenario?.pace;
    final dreamId = current?.dreamId;
    final token = accessToken;
    if (current == null ||
        current.dreamMode == 'rpg' ||
        pace == null ||
        dreamId == null ||
        token == null ||
        paceBusy ||
        transitioning ||
        current.status != 'DREAM_ACTIVE') {
      return;
    }
    final generation = bookGeneration;
    if (handoffReadOnly || sceneCardBusy || sending) return;
    _invalidateRead();
    paceBusy = true;
    sceneNotice = null;
    notifyListeners();
    try {
      final updated = await backend().changeDreamPace(
        token: token,
        dreamId: dreamId,
        mode: mode,
        paused: paused,
        version: pace.version,
      );
      if (!isLive(generation)) return;
      if (updated != null && state?.scenario != null) {
        final s = state!.scenario!;
        state = state!.copyWith(
          scenario: DreamScenarioProgress(
            scriptId: s.scriptId,
            stageTurns: s.stageTurns,
            endingState: s.endingState,
            pace: updated,
          ),
        );
        if (state?.handoff != null) await _readState();
      } else {
        await _readState();
      }
    } catch (_) {
      if (!isLive(generation)) return;
      sceneNotice = 'pace_failed';
      await _readState();
    } finally {
      if (isLive(generation)) {
        paceBusy = false;
        notifyListeners();
      }
    }
  }

  /// Local display invalidation only. Does not POST exit/wake/archive.
  void invalidateLocalSession({required bool clearSettings}) {
    advanceGeneration();
    finishReveal();
    resetLibrary(clearSettings: clearSettings);
    messages.clear();
    handoffChanged = false;
    handoffReadOnly = false;
    _localLegacy = false;
    _refreshRequired = false;
    loadingState = false;
    entering = false;
    sending = false;
    sceneCardBusy = false;
    paceBusy = false;
    sceneNotice = null;
    composerDraft = null;
    transitioning = false;
    transitionFailed = false;
    notifyListeners();
    restartPollingIfNeeded();
  }

  @override
  Future<void> loadState({bool silent = false}) async {
    if (sending || sceneCardBusy || paceBusy || entering || transitioning) {
      return;
    }
    await _readState(silent: silent);
  }

  Future<void> _readState({
    bool silent = true,
    bool justEntered = false,
  }) async {
    final token = accessToken;
    if (loadingState || token == null) return;
    final generation = bookGeneration;
    final client = backend();
    final epoch = ++_readEpoch;
    loadingState = true;
    if (!silent) {
      error = null;
      notifyListeners();
    }
    try {
      final loaded = await client.loadDreamState(
        token: token,
        charId: charId(),
      );
      if (!isLive(generation) || epoch != _readEpoch) return;
      _acceptState(loaded, justEntered: justEntered);
      _initiativeTimer?.cancel();
      if (loaded.openingStatus == 'pending' ||
          loaded.suggestion?['pending'] == true) {
        _initiativeTimer = Timer(const Duration(milliseconds: 750), () {
          if (isLive(generation) &&
              epoch == _readEpoch &&
              state?.dreamId == loaded.dreamId &&
              !sending) {
            unawaited(_readState());
          }
        });
      }
      error = null;
    } catch (e) {
      if (!isLive(generation) || epoch != _readEpoch) return;
      if (state?.handoff != null) handoffReadOnly = true;
      error = e is BackendException ? e.message : e.toString();
    } finally {
      if (isLive(generation) && epoch == _readEpoch) {
        loadingState = false;
        notifyListeners();
      }
    }
  }

  int? _choiceGeneration;
  Map<String, dynamic> _choices = {};
  Map<String, dynamic> get sessionChoices =>
      _choiceGeneration == bookGeneration ? _choices : const {};

  Future<void> chooseSession(
    Map<String, dynamic> choices,
    DreamState original,
  ) async {
    if (original.isActive) {
      final token = accessToken;
      if (token == null || original.dreamId != state?.dreamId) return;
      await backend().reviseDream(
        token,
        original.dreamId!,
        original.sessionSpec!['revision'] as int,
        choices,
      );
      if (original.dreamId == state?.dreamId) await _readState();
    } else {
      _choices = choices;
      _choiceGeneration = bookGeneration;
      notifyListeners();
    }
  }

  Future<void> enter() async {
    final token = accessToken;
    if (entering || transitioning || token == null || hasSession) return;
    if (!canEnterSelectedMode) return;
    final generation = bookGeneration;
    final client = backend();
    final mode = selectedMode;
    final scriptId = (mode == 'scenario' || mode == 'rpg')
        ? selectedScriptId
        : null;
    _invalidateRead();
    entering = true;
    error = null;
    notifyListeners();
    try {
      final choices = Map<String, dynamic>.from(sessionChoices)
        ..removeWhere(
          (k, _) =>
              !(state?.sessionFields.any(
                    (f) => f['key'] == k && (f['modes'] as List).contains(mode),
                  ) ??
                  false),
        );
      final accepted = choices.isNotEmpty
          ? await client.enterConfiguredDream(
              token: token,
              charId: charId(),
              dreamMode: mode,
              scriptId: scriptId,
              scenarioGraphVersion: mode == 'scenario'
                  ? selectedStory?.graphVersion
                  : null,
              choices: choices,
            )
          : await client.enterDream(
              token: token,
              charId: charId(),
              dreamMode: mode == 'sandbox' ? null : mode,
              scriptId: scriptId,
              scenarioGraphVersion: mode == 'scenario'
                  ? selectedStory?.graphVersion
                  : null,
            );
      if (!accepted) {
        if (!isLive(generation)) return;
        error = '后端没有允许这次入梦';
        return;
      }
      if (!isLive(generation)) return;
      await _readState(justEntered: true);
      if (!isLive(generation)) return;
      if (messages.isEmpty && state?.handoff == null) {
        messages.add(
          ChatMessage(role: 'system', text: '— 坠入梦中 —', time: dreamTimeLabel()),
        );
      }
      scrollDreamToBottom();
    } on BackendException catch (e) {
      if (!isLive(generation)) return;
      error = e.message;
    } finally {
      if (isLive(generation)) {
        entering = false;
        notifyListeners();
      }
    }
  }

  void send(String text) {
    if (state?.dreamMode == 'rpg') return;
    final message = text.trim();
    if (message.isEmpty || state?.status != 'DREAM_ACTIVE') return;
    if (handoffReadOnly || sceneCardBusy || paceBusy) return;
    if (sending || transitioning || accessToken == null) return;
    _invalidateRead();
    handoffChanged = false;
    sending = true;
    error = null;
    messages.add(ChatMessage(role: 'you', text: message, time: dreamTimeLabel()));
    notifyListeners();
    scrollDreamToBottom();
    unawaited(_send(message));
  }

  Future<void> _send(String message) async {
    final token = accessToken;
    final generation = bookGeneration;
    final client = backend();
    if (token == null) return;
    try {
      final snapshot = state?.handoff;
      final id = state?.dreamId;
      final response = snapshot == null
          ? await client.sendDreamChat(message, token: token)
          : await client.sendDreamHandoff(
              message,
              token: token,
              dreamId: id!,
              revision: snapshot.revision,
            );
      if (snapshot != null &&
          (response.dreamId != id || response.error?.isNotEmpty == true)) {
        throw const BackendException('dream_session_mismatch', statusCode: 409);
      }
      if (!isLive(generation)) return;
      await appendDreamResponse(response, generation);
      if (!isLive(generation)) return;
      if (response.exitAccepted || response.forceExited || snapshot != null) {
        await _readState();
      }
      scrollDreamToBottom();
    } catch (e) {
      if (isLive(generation)) {
        if (state?.handoff != null) {
          final id = state?.dreamId;
          _refreshRequired = true;
          handoffReadOnly = true;
          if (messages.isNotEmpty && messages.last.role == 'you') {
            messages.removeLast();
          }
          await _readState();
          if (!isLive(generation) || id != state?.dreamId) return;
          handoffChanged = true;
          fillComposer(message);
        } else {
          error = e is BackendException ? e.message : e.toString();
        }
      }
    } finally {
      if (isLive(generation)) sending = false;
      notifyListeners();
    }
  }

  Future<DreamWakeResult?> wake() async {
    final token = accessToken;
    if (transitioning || entering || token == null) return null;
    final generation = bookGeneration;
    final client = backend();
    _invalidateRead();
    transitioning = true;
    transitionFailed = false;
    notifyListeners();
    try {
      final result = await client.dreamWake(token: token);
      if (!isLive(generation)) return null;
      transitionFailed = !result.retained && !result.confirmedClosed;
      return result;
    } catch (_) {
      if (!isLive(generation)) return null;
      transitionFailed = true;
      return null;
    } finally {
      if (isLive(generation)) {
        transitioning = false;
        notifyListeners();
      }
    }
  }

  Future<void> resume() async {
    final token = accessToken;
    if (token == null || transitioning) return;
    final generation = bookGeneration;
    final client = backend();
    _invalidateRead();
    transitioning = true;
    transitionFailed = false;
    notifyListeners();
    try {
      await client.dreamResume(token: token);
      if (!isLive(generation)) return;
    } catch (_) {
      if (!isLive(generation)) return;
      transitionFailed = true;
    } finally {
      if (isLive(generation)) {
        transitioning = false;
        notifyListeners();
      }
    }
    if (isLive(generation)) await loadState(silent: true);
  }

  Future<bool> exit({bool callBackendExit = true}) async {
    final token = accessToken;
    if (transitioning || entering) return false;
    final generation = bookGeneration;
    final client = backend();
    _invalidateRead();
    transitioning = true;
    transitionFailed = false;
    notifyListeners();
    var closed = false;
    try {
      if (callBackendExit) {
        if (token == null ||
            !(await client.exitDream(token: token)).confirmedClosed) {
          if (!isLive(generation)) return false;
          transitionFailed = true;
          return false;
        }
      }
      if (!isLive(generation)) return false;
      advanceGeneration();
      sending = false;
      finishReveal();
      stopPolling();
      state = null;
      stats = null;
      error = null;
      messages.clear();
      closed = true;
      return true;
    } catch (_) {
      if (!isLive(generation)) return false;
      transitionFailed = true;
      return false;
    } finally {
      // Success increments generation once. Identity invalidation increments
      // independently. Only this call may clear transitioning.
      final expected = closed ? generation + 1 : generation;
      if (!disposed && bookGeneration == expected) {
        transitioning = false;
        notifyListeners();
      }
    }
  }
}
