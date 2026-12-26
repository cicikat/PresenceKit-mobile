import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/app_models.dart';
import 'chat_controller.dart';
import 'dream_rpg_controller.dart';
import '../services/backend_client.dart';

class DreamController extends ChangeNotifier {
  DreamController({
    required BackendClient Function() backend,
    required String? Function() token,
    String? Function()? charId,
  }) : _backend = backend,
       _token = token,
       _charId = charId ?? (() => null);

  final BackendClient Function() _backend;
  final String? Function() _token;
  final String? Function() _charId;
  final ScrollController scrollController = ScrollController();
  final List<ChatMessage> messages = [];
  Timer? _stateTimer;

  DreamState? state;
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
    final same = previous?.dreamId == loaded.dreamId &&
        previous?.dreamMode == loaded.dreamMode;
    final snapshot = loaded.handoff;
    final oldRevision = previous?.handoff?.revision;
    if (same && snapshot != null && oldRevision != null &&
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
    _localLegacy = !loaded.handoffOffered &&
        (justEntered || (same && _localLegacy));
    handoffReadOnly = loaded.isActive &&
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
  DreamStats? stats;
  DreamSettings? settings;
  DreamCapabilities capabilities = const DreamCapabilities();
  List<DreamScenarioOption> scenarios = const [];
  List<PromptAssetOption> worlds = [];
  List<PromptAssetOption> presets = [];
  String selectedMode = 'sandbox';
  String? selectedScriptId;
  String? error;
  String? settingsError;
  String? scenariosError;
  bool loadingState = false;
  bool loadingCapabilities = false;
  bool loadingScenarios = false;
  bool entering = false;
  bool sending = false;
  bool loadingSettings = false;
  bool savingSettings = false;
  bool sceneCardBusy = false;
  bool paceBusy = false;
  bool transitioning = false;
  bool transitionFailed = false;
  String? composerDraft;
  int composerDraftRevision = 0;
  String? sceneNotice;
  bool get closing => state?.status == 'DREAM_CLOSING';
  bool get waitingForChoice => state?.status == 'DREAM_EXIT_REQUESTED';
  bool get hasSession => state?.isActive == true || closing;
  bool get canReadBook =>
      _accessToken != null && (_charId()?.trim().isNotEmpty ?? false);
  int get bookGeneration => _generation;

  /// Creates an isolated RPG controller bound to the same node and token.
  DreamRpgController createRpgController() => DreamRpgController(
    backend: _backend,
    token: () => _accessToken,
  );

  bool get canEnterSelectedMode {
    switch (selectedMode) {
      case 'sandbox':
        return true;
      case 'scenario':
        return selectedScriptId != null && selectedScriptId!.isNotEmpty;
      case 'rpg':
        return capabilities.supportsMode('rpg') &&
            selectedScriptId != null &&
            selectedScriptId!.isNotEmpty;
      case 'mirror':
      default:
        return false;
    }
  }

  void selectMode(String mode) {
    if (!const {'sandbox', 'scenario', 'rpg', 'mirror'}.contains(mode)) return;
    if (selectedMode == mode) return;
    selectedMode = mode;
    error = null;
    notifyListeners();
  }

  void selectScript(String? scriptId) {
    final cleaned = scriptId?.trim();
    final next = (cleaned == null || cleaned.isEmpty) ? null : cleaned;
    if (selectedScriptId == next) return;
    selectedScriptId = next;
    error = null;
    notifyListeners();
  }

  void fillComposer(String text) {
    final value = text.trim();
    if (value.isEmpty) return;
    composerDraft = value;
    composerDraftRevision++;
    sceneNotice = null;
    notifyListeners();
  }

  Future<void> _appendDreamResponse(
    DreamChatResponse response,
    int generation,
  ) async {
    if (response.sceneCard != null && state != null) {
      state = state!.copyWith(sceneCard: response.sceneCard);
    }
    if (response.saved) {
      sceneNotice = 'saved';
    }
    if (response.error != null && response.error!.trim().isNotEmpty) {
      messages.add(
        ChatMessage(
          role: 'system',
          text: '（${response.error}）',
          time: _nowLabel(),
        ),
      );
      return;
    }
    final hasReply = response.reply.trim().isNotEmpty ||
        response.segments.isNotEmpty;
    if (!hasReply) return;
    final segments = response.segments.isNotEmpty
        ? response.segments
        : [NarrativeSegment(type: 'say', text: response.reply)];
    for (final segment in segments) {
      for (final part in _splitReply(segment.text)) {
        if (!_live(generation)) return;
        final done = Completer<void>();
        _revealDone = done;
        final revealed = ChatMessage(
          role: 'him',
          text: part,
          time: _nowLabel(),
          animate: true,
          segments: [NarrativeSegment(type: segment.type, text: part)],
        );
        messages.add(revealed);
        _revealingId = revealed.id;
        notifyListeners();
        _scrollToBottom();
        final duration = Duration(
          milliseconds:
              (part.characters.length / ChatController.revealCps * 1000)
                  .round()
                  .clamp(1, 60000) +
              120,
        );
        final timer = Timer(duration, () {
          if (!done.isCompleted) done.complete();
        });
        final follow = Timer.periodic(const Duration(milliseconds: 100), (_) {
          if (_disposed || !scrollController.hasClients) return;
          final position = scrollController.position;
          if (position.maxScrollExtent - position.pixels < 100) {
            scrollController.jumpTo(position.maxScrollExtent);
          }
        });
        await done.future;
        timer.cancel();
        follow.cancel();
        if (!_live(generation)) return;
        markRevealStarted(revealed);
        if (identical(_revealDone, done)) _revealDone = null;
      }
    }
  }

  Future<void> submitSceneChoice(DreamSceneChoice choice) async {
    final card = state?.sceneCard;
    if (choice.action == 'fill') {
      fillComposer(choice.text.isNotEmpty ? choice.text : choice.label);
      return;
    }
    final token = _accessToken;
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
    final token = _accessToken;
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
    final generation = _generation;
    if (handoffReadOnly || paceBusy) return;
    _invalidateRead();
    sceneCardBusy = true;
    sending = userEcho != null && userEcho.trim().isNotEmpty;
    sceneNotice = null;
    error = null;
    if (sending) {
      messages.add(
        ChatMessage(role: 'you', text: userEcho!.trim(), time: _nowLabel()),
      );
    }
    notifyListeners();
    _scrollToBottom();
    try {
      final response = await _backend().submitDreamChoice(
        token: token,
        dreamId: card.dreamId!,
        choiceId: choiceId,
        choiceToken: card.token!,
        turn: card.turn,
      );
      if (!_live(generation)) return;
      await _appendDreamResponse(response, generation);
      if (!_live(generation)) return;
      if (response.exitAccepted || response.forceExited ||
          response.sceneCard == null || state?.handoff != null) {
        await _readState();
      }
      _scrollToBottom();
    } on BackendException catch (e) {
      if (!_live(generation)) return;
      if (e.statusCode == 409) {
        sceneNotice = 'expired';
        _refreshRequired = true;
        await _readState();
      } else {
        error = e.message;
      }
    } catch (e) {
      if (_live(generation)) error = e.toString();
    } finally {
      if (_live(generation)) {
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
    final token = _accessToken;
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
    final generation = _generation;
    if (handoffReadOnly || sceneCardBusy || sending) return;
    _invalidateRead();
    paceBusy = true;
    sceneNotice = null;
    notifyListeners();
    try {
      final updated = await _backend().changeDreamPace(
        token: token,
        dreamId: dreamId,
        mode: mode,
        paused: paused,
        version: pace.version,
      );
      if (!_live(generation)) return;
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
      if (!_live(generation)) return;
      sceneNotice = 'pace_failed';
      await _readState();
    } finally {
      if (_live(generation)) {
        paceBusy = false;
        notifyListeners();
      }
    }
  }

  Future<Map<String, dynamic>> readBook({
    String? dreamId,
    int offset = 0,
  }) async {
    final token = _accessToken;
    final character = _charId()?.trim();
    final generation = _generation;
    if (token == null || character == null || character.isEmpty || _disposed) {
      throw StateError('Dream book unavailable');
    }
    final page = await _backend().readDreamBook(
      token: token,
      charId: character,
      dreamId: dreamId,
      offset: offset,
    );
    if (!_live(generation) ||
        _charId()?.trim() != character ||
        _accessToken != token ||
        page['char_id'] != character ||
        (dreamId != null && page['dream_id'] != dreamId)) {
      throw StateError('Dream book scope changed');
    }
    return page;
  }

  bool _disposed = false;
  int _generation = 0;
  Completer<void>? _revealDone;
  int? _revealingId;
  bool _pollingWanted = false;

  void markRevealStarted(ChatMessage message) {
    final index = messages.indexWhere((m) => m.id == message.id);
    if (index >= 0) messages[index] = messages[index].settled();
  }

  void finishReveal([int? messageId]) {
    if (messageId != null && messageId != _revealingId) return;
    if (_revealDone?.isCompleted == false) _revealDone!.complete();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  String? get _accessToken {
    final value = _token()?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  bool _live(int generation) => !_disposed && generation == _generation;

  Future<void> startPolling() async {
    if (_disposed) return;
    _pollingWanted = true;
    if (_stateTimer != null) {
      unawaited(loadState(silent: true));
      return;
    }
    unawaited(loadState());
    unawaited(loadStats());
    unawaited(loadCapabilities());
    unawaited(loadScenarios());
    unawaited(loadSettings());
    _stateTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => unawaited(loadState(silent: true)),
    );
  }

  void stopPolling() {
    _pollingWanted = false;
    _stateTimer?.cancel();
    _stateTimer = null;
  }

  /// Local display invalidation only. Does not POST exit/wake/archive.
  void invalidateLocalSession({required bool clearSettings}) {
    _generation++;
    finishReveal();
    _stateTimer?.cancel();
    _stateTimer = null;
    messages.clear();
    handoffChanged = false;
    handoffReadOnly = false;
    _localLegacy = false;
    _refreshRequired = false;
    state = null;
    stats = null;
    error = null;
    settingsError = null;
    scenariosError = null;
    loadingState = false;
    loadingCapabilities = false;
    loadingScenarios = false;
    entering = false;
    sending = false;
    loadingSettings = false;
    savingSettings = false;
    sceneCardBusy = false;
    paceBusy = false;
    sceneNotice = null;
    composerDraft = null;
    transitioning = false;
    transitionFailed = false;
    if (clearSettings) {
      settings = null;
      worlds = [];
      presets = [];
      capabilities = const DreamCapabilities();
      scenarios = const [];
      selectedMode = 'sandbox';
      selectedScriptId = null;
    }
    notifyListeners();
    if (_pollingWanted && !_disposed) unawaited(startPolling());
  }

  Future<void> loadCapabilities() async {
    final token = _accessToken;
    if (loadingCapabilities || token == null) return;
    final generation = _generation;
    loadingCapabilities = true;
    try {
      final loaded = await _backend().loadDreamCapabilities(token: token);
      if (!_live(generation)) return;
      capabilities = loaded;
    } catch (_) {
      if (!_live(generation)) return;
      // Keep safe default (sandbox only) when capability discovery is unavailable.
      capabilities = const DreamCapabilities();
    } finally {
      if (_live(generation)) {
        loadingCapabilities = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadScenarios() async {
    final token = _accessToken;
    if (loadingScenarios || token == null) return;
    final generation = _generation;
    loadingScenarios = true;
    scenariosError = null;
    notifyListeners();
    try {
      final loaded = await _backend().loadDreamScenarios(token: token);
      if (!_live(generation)) return;
      scenarios = loaded;
      if (selectedScriptId != null &&
          !scenarios.any((item) => item.id == selectedScriptId)) {
        selectedScriptId = null;
      }
      if (selectedScriptId == null && scenarios.isNotEmpty) {
        final first = scenarios.firstWhere(
          (item) => item.progressable,
          orElse: () => scenarios.first,
        );
        selectedScriptId = first.id;
      }
    } on BackendException catch (e) {
      if (!_live(generation)) return;
      scenariosError = e.message;
    } catch (e) {
      if (!_live(generation)) return;
      scenariosError = e.toString();
    } finally {
      if (_live(generation)) {
        loadingScenarios = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadState({bool silent = false}) async {
    if (sending || sceneCardBusy || paceBusy || entering) return;
    await _readState(silent: silent);
  }

  Future<void> _readState({
    bool silent = true,
    bool justEntered = false,
  }) async {
    final token = _accessToken;
    if (loadingState || token == null) return;
    final generation = _generation;
    final backend = _backend();
    final epoch = ++_readEpoch;
    loadingState = true;
    if (!silent) {
      error = null;
      notifyListeners();
    }
    try {
      final loaded = await backend.loadDreamState(
        token: token,
        charId: _charId(),
      );
      if (!_live(generation) || epoch != _readEpoch) return;
      _acceptState(loaded, justEntered: justEntered);
      error = null;
    } catch (e) {
      if (!_live(generation) || epoch != _readEpoch) return;
      if (state?.handoff != null) handoffReadOnly = true;
      error = e is BackendException ? e.message : e.toString();
    } finally {
      if (_live(generation) && epoch == _readEpoch) {
        loadingState = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadStats() async {
    final token = _accessToken;
    if (token == null) return;
    final generation = _generation;
    try {
      final loaded = await _backend().loadDreamStats(
        token: token,
        charId: _charId(),
      );
      if (!_live(generation)) return;
      stats = loaded;
      notifyListeners();
    } catch (_) {
      // Keep the last successful stats when a read-only refresh fails.
    }
  }

  Future<void> enter() async {
    final token = _accessToken;
    if (entering || transitioning || token == null || hasSession) return;
    if (!canEnterSelectedMode) return;
    final generation = _generation;
    final backend = _backend();
    final mode = selectedMode;
    final scriptId = (mode == 'scenario' || mode == 'rpg')
        ? selectedScriptId
        : null;
    _invalidateRead();
    entering = true;
    error = null;
    notifyListeners();
    try {
      if (!await backend.enterDream(
        token: token,
        charId: _charId(),
        dreamMode: mode == 'sandbox' ? null : mode,
        scriptId: scriptId,
      )) {
        if (!_live(generation)) return;
        error = '后端没有允许这次入梦';
        return;
      }
      if (!_live(generation)) return;
      await _readState(justEntered: true);
      if (!_live(generation)) return;
      if (messages.isEmpty && state?.handoff == null) {
        messages.add(
          ChatMessage(role: 'system', text: '— 坠入梦中 —', time: _nowLabel()),
        );
      }
      _scrollToBottom();
    } on BackendException catch (e) {
      if (!_live(generation)) return;
      error = e.message;
    } finally {
      if (_live(generation)) {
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
    if (sending || transitioning || _accessToken == null) return;
    _invalidateRead();
    handoffChanged = false;
    sending = true;
    error = null;
    messages.add(ChatMessage(role: 'you', text: message, time: _nowLabel()));
    notifyListeners();
    _scrollToBottom();
    unawaited(_send(message));
  }

  Future<void> _send(String message) async {
    final token = _accessToken;
    final generation = _generation;
    final backend = _backend();
    if (token == null) return;
    try {
      final snapshot = state?.handoff;
      final id = state?.dreamId;
      final response = snapshot == null
          ? await backend.sendDreamChat(message, token: token)
          : await backend.sendDreamHandoff(
              message,
              token: token,
              dreamId: id!,
              revision: snapshot.revision,
            );
      if (snapshot != null && response.dreamId != id) {
        throw const BackendException('dream_session_mismatch', statusCode: 409);
      }
      if (!_live(generation)) return;
      await _appendDreamResponse(response, generation);
      if (!_live(generation)) return;
      if (response.exitAccepted || response.forceExited || snapshot != null) {
        await _readState();
      }
      _scrollToBottom();
    } catch (e) {
      if (_live(generation)) {
        if (state?.handoff != null) {
          final id = state?.dreamId;
          _refreshRequired = true;
          handoffReadOnly = true;
          if (messages.isNotEmpty && messages.last.role == 'you') {
            messages.removeLast();
          }
          await _readState();
          if (!_live(generation) || id != state?.dreamId) return;
          handoffChanged = true;
          fillComposer(message);
        } else {
          error = e is BackendException ? e.message : e.toString();
        }
      }
    } finally {
      if (_live(generation)) sending = false;
      notifyListeners();
    }
  }

  Future<DreamWakeResult?> wake() async {
    final token = _accessToken;
    if (transitioning || entering || token == null) return null;
    final generation = _generation;
    final backend = _backend();
    transitioning = true;
    transitionFailed = false;
    notifyListeners();
    try {
      final result = await backend.dreamWake(token: token);
      if (!_live(generation)) return null;
      transitionFailed = !result.retained && !result.confirmedClosed;
      return result;
    } catch (_) {
      if (!_live(generation)) return null;
      transitionFailed = true;
      return null;
    } finally {
      if (_live(generation)) {
        transitioning = false;
        notifyListeners();
      }
    }
  }

  Future<void> resume() async {
    final token = _accessToken;
    if (token == null || transitioning) return;
    final generation = _generation;
    final backend = _backend();
    transitioning = true;
    transitionFailed = false;
    notifyListeners();
    try {
      await backend.dreamResume(token: token);
      if (!_live(generation)) return;
    } catch (_) {
      if (!_live(generation)) return;
      transitionFailed = true;
    } finally {
      if (_live(generation)) {
        transitioning = false;
        notifyListeners();
      }
    }
    if (_live(generation)) await loadState(silent: true);
  }

  Future<bool> exit({bool callBackendExit = true}) async {
    final token = _accessToken;
    if (transitioning || entering) return false;
    final generation = _generation;
    final backend = _backend();
    transitioning = true;
    transitionFailed = false;
    notifyListeners();
    var closed = false;
    try {
      if (callBackendExit) {
        if (token == null ||
            !(await backend.exitDream(token: token)).confirmedClosed) {
          if (!_live(generation)) return false;
          transitionFailed = true;
          return false;
        }
      }
      if (!_live(generation)) return false;
      _generation++;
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
      if (!_live(generation)) return false;
      transitionFailed = true;
      return false;
    } finally {
      // Success increments generation once. Identity invalidation increments
      // independently. Only this call may clear transitioning.
      final expected = closed ? generation + 1 : generation;
      if (!_disposed && _generation == expected) {
        transitioning = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadSettings() async {
    final token = _accessToken;
    if (loadingSettings) return;
    if (token == null) {
      settings = null;
      worlds = [];
      presets = [];
      settingsError = null;
      notifyListeners();
      return;
    }
    final generation = _generation;
    final backend = _backend();
    loadingSettings = true;
    settingsError = null;
    settings = null;
    worlds = [];
    presets = [];
    notifyListeners();
    try {
      final loadedSettings = await backend.loadDreamSettings(
        token: token,
        charId: _charId(),
      );
      final loadedWorlds = await backend.loadDreamOptions(
        token: token,
        worlds: true,
      );
      final loadedPresets = await backend.loadDreamOptions(
        token: token,
        worlds: false,
      );
      if (!_live(generation) || token != _accessToken) return;
      settings = loadedSettings;
      worlds = loadedWorlds;
      presets = loadedPresets;
    } on BackendException catch (e) {
      if (!_live(generation) || token != _accessToken) return;
      settingsError = e.message;
    } finally {
      if (_live(generation)) {
        loadingSettings = false;
        notifyListeners();
      }
    }
  }

  Future<void> updateSettings({
    bool? enableDreamLorebook,
    String? worldLayer,
    String? jailbreakPreset,
    List<String>? jailbreakPresets,
    String? memoryAccess,
    String? boundaryLevel,
    String? lucidMode,
  }) async {
    final token = _accessToken;
    if (savingSettings ||
        loadingSettings ||
        state?.isActive == true ||
        token == null) {
      return;
    }
    final generation = _generation;
    final backend = _backend();
    savingSettings = true;
    settingsError = null;
    notifyListeners();
    try {
      final updated = await backend.updateDreamSettings(
        token: token,
        charId: _charId(),
        enableDreamLorebook: enableDreamLorebook,
        worldLayer: worldLayer,
        jailbreakPreset: jailbreakPreset,
        jailbreakPresets: jailbreakPresets,
        memoryAccess: memoryAccess,
        boundaryLevel: boundaryLevel,
        lucidMode: lucidMode,
      );
      if (!_live(generation) || token != _accessToken) return;
      settings = updated;
    } on BackendException catch (e) {
      if (!_live(generation) || token != _accessToken) return;
      settingsError = e.message;
    } finally {
      if (_live(generation)) {
        savingSettings = false;
        notifyListeners();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !scrollController.hasClients) return;
      if (scrollController.position.maxScrollExtent -
              scrollController.position.pixels >
          260) {
        return;
      }
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  static String _nowLabel() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  static List<String> _splitReply(String reply) => reply
      .split(RegExp(r'\n\s*\n'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    finishReveal();
    stopPolling();
    scrollController.dispose();
    super.dispose();
  }
}
