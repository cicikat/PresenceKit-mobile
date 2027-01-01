import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../services/backend_client.dart';

/// Character-scoped catalog, book and settings. All asynchronous reads share
/// the same generation as the active session.
abstract class DreamLibraryController extends ChangeNotifier {
  DreamLibraryController({
    required BackendClient Function() backend,
    required String? Function() token,
    String? Function()? charId,
  }) : _backend = backend,
       _token = token,
       _charId = charId ?? (() => null);

  final BackendClient Function() _backend;
  final String? Function() _token;
  final String? Function() _charId;
  Timer? _stateTimer;

  DreamState? state;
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
  bool loadingCapabilities = false;
  bool loadingScenarios = false;
  bool loadingSettings = false;
  bool savingSettings = false;
  bool _disposed = false;
  int _generation = 0;
  bool _pollingWanted = false;

  @protected
  bool get disposed => _disposed;

  @protected
  BackendClient backend() => _backend();

  @protected
  String? charId() => _charId();

  @protected
  void advanceGeneration() => _generation++;

  @protected
  bool isLive(int generation) => _live(generation);

  @protected
  String? get accessToken => _accessToken;

  Future<void> loadState({bool silent = false});

  bool get canReadBook =>
      _accessToken != null && (_charId()?.trim().isNotEmpty ?? false);
  int get bookGeneration => _generation;

  List<DreamScenarioOption> get availableStories => scenarios
      .where(
        (story) =>
            story.graphVersion == null ||
            (selectedMode == 'scenario' && story.graphVersion == 1),
      )
      .toList();

  DreamScenarioOption? get selectedStory =>
      availableStories.where((item) => item.id == selectedScriptId).firstOrNull;

  bool get canEnterSelectedMode {
    switch (selectedMode) {
      case 'sandbox':
        return true;
      case 'scenario':
        return selectedStory != null;
      case 'rpg':
        return capabilities.supportsMode('rpg') && selectedStory != null;
      case 'mirror':
      default:
        return false;
    }
  }

  void selectMode(String mode) {
    if (!const {'sandbox', 'scenario', 'rpg', 'mirror'}.contains(mode)) return;
    if (selectedMode == mode) return;
    selectedMode = mode;
    if (selectedStory == null) selectedScriptId = null;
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

  @protected
  void resetLibrary({required bool clearSettings}) {
    _stateTimer?.cancel();
    _stateTimer = null;
    state = null;
    stats = null;
    error = null;
    settingsError = null;
    scenariosError = null;
    loadingCapabilities = false;
    loadingScenarios = false;
    loadingSettings = false;
    savingSettings = false;
    if (clearSettings) {
      settings = null;
      worlds = [];
      presets = [];
      capabilities = const DreamCapabilities();
      scenarios = const [];
      selectedMode = 'sandbox';
      selectedScriptId = null;
    }
  }

  @protected
  void restartPollingIfNeeded() {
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
      final seen = <String>{};
      scenarios = loaded
          .where((item) => item.id.isNotEmpty && seen.add(item.id))
          .toList();
      if (selectedScriptId != null &&
          !scenarios.any((item) => item.id == selectedScriptId)) {
        selectedScriptId = null;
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
        etag: settings?.etag,
        charId: settings?.editorId ?? _charId(),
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

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    stopPolling();
    super.dispose();
  }
}
