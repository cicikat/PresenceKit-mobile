import 'shell/session_actions.dart';
import 'shell/shell_system_ui.dart';
import 'shell/shell_host.dart';
import 'shell/connection_dialogs.dart';
import 'shell/device_actions.dart';
import 'shell/settings_actions.dart';
import 'shell/vault_actions.dart';
import 'shell/route_view.dart';
import '../models/dream_appearance.dart';
import '../widgets/dream_flow_surface.dart';
import '../models/ui_layout.dart';
import '../widgets/moonlit_scene.dart';
import '../widgets/conversation_presentation.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/attachment_coordinator.dart';
import '../controllers/capability_settings_controller.dart';
import '../controllers/chat_controller.dart';
import '../controllers/vault_controller.dart';
import '../controllers/life_records_controller.dart';
import '../controllers/connection_controller.dart';
import '../controllers/device_controller.dart';
import '../controllers/dream_controller.dart';
import '../controllers/diary_controller.dart';
import '../controllers/garden_controller.dart';
import '../controllers/locale_controller.dart';
import '../controllers/profile_appearance_controller.dart';
import '../controllers/profile_status_controller.dart';
import '../controllers/theme_controller.dart';
import '../controllers/personalization_controller.dart';
import '../controllers/voice_input_controller.dart';
import '../models/app_models.dart';
import '../models/screen_context.dart';
import '../services/app_settings_store.dart';
import '../services/backend_client.dart';
import '../services/device_services.dart';


class CompanionApp extends StatefulWidget {
  const CompanionApp({
    super.key,
    this.settingsStore = const AppSettingsStore(),
    this.backendClient,
    this.localeController,
  });

  final AppSettingsStore settingsStore;
  final BackendClient? backendClient;
  final LocaleController? localeController;

  @override
  State<CompanionApp> createState() => _CompanionAppState();
}

class _CompanionAppState extends State<CompanionApp>
    with WidgetsBindingObserver
    implements ConnectionHost, DeviceHost, SessionHost, SettingsHost, VaultHost, RouteHost {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  AppRoute _route = AppRoute.chat;
  bool _restoreComplete = false;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  String? _backendError;
  late final SettingsStore _settings;
  late final DeviceControlService _deviceService;
  late final ScreenSensorService _screenService;
  late final RelayStatusService _relayService;
  late final ConnectionController _connectionController;
  late final DeviceController _deviceController;
  late final VoiceService _voiceService;
  late final VoiceInputController _voiceInputController;
  late final ChatController _chatController;
  late final VaultController _vaultController;
  late final DreamController _dreamController;
  late final GardenController _gardenController;
  late final DiaryController _diaryController;
  late final LifeRecordsController _lifeRecordsController;
  late final ThemeController _themeController;
  late final PersonalizationController _personalization;
  late final ProfileStatusController _profileStatusController;
  late final ProfileAppearanceController _profileAppearance;
  late final CapabilitySettingsController _capabilitySettings;
  late final AttachmentCoordinator _attachments;
  late final LocaleController _localeController;
  late final bool _ownsLocaleController;

  BackendClient get _backend => _connectionController.backend;
  String get _backendBaseUrl => _connectionController.baseUrl;
  String get _adminToken => _connectionController.token;
  String get _ownerUserId => _connectionController.ownerUserId;
  @override
  YxPalette get c {
    if (_route == AppRoute.dream && isFlowDream(_themeController.dreamLayout)) {
      return dreamFlowPalette(
        _themeController.dreamLayout,
        _themeController.isDark,
      );
    }
    final custom = _themeController.activePalette;
    if (_route == AppRoute.dream &&
        _themeController.dreamLayout == DreamLayout.moonlit) {
      return moonlitPalette(YxPalette.dark);
    }
    if (custom != null) return custom;
    final base = _themeController.isDark ? YxPalette.dark : YxPalette.light;
    return dailyLayoutPalette(_themeController.dailyLayout, base);
  }

  bool get _hasAdminToken => _adminToken.trim().isNotEmpty;
  String? get _currentCharacterId => _profileAppearance.currentCharacterId;
  String get _profileDisplayName => _profileAppearance.profileDisplayName;
  YxPrefs get _prefs => _profileAppearance.prefs;

  @override
  String requireAdminToken() {
    final token = _adminToken.trim();
    if (token.isEmpty) {
      throw const BackendException('Please enter an access credential first');
    }
    return token;
  }

  @override
  void initState() {
    super.initState();
    _ownsLocaleController = widget.localeController == null;
    _localeController = widget.localeController ?? LocaleController();
    if (!_localeController.loaded) unawaited(_localeController.load());
    final settingsStore = widget.settingsStore;
    _settings = SettingsStore(settingsStore);
    _personalization = PersonalizationController(settingsStore)
      ..addListener(_handleThemeChanged);
    _themeController = ThemeController(
      loadPersisted: _settings.loadCustomThemePalette,
      savePersisted: _settings.saveCustomThemePalette,
      saveDreamPersisted: (value) =>
          _settings.saveCustomThemePalette(value, reportFailure: true),
    );
    _themeController.addListener(_handleThemeChanged);

    _deviceService = DeviceControlService(settingsStore);
    _screenService = ScreenSensorService(settingsStore);
    _relayService = RelayStatusService(settingsStore);
    _connectionController = ConnectionController(
      settingsStore: settingsStore,
      backendClient: widget.backendClient,
    );
    _lifeRecordsController = LifeRecordsController(
      origin: () => _backendBaseUrl,
      owner: () => _ownerUserId,
      character: () => _currentCharacterId ?? '',
    );
    _connectionController.addListener(_lifeRecordsController.connectionChanged);
    _profileStatusController = ProfileStatusController(
      backend: () => _backend,
      token: () => _adminToken,
      charId: () => _currentCharacterId,
    );
    _profileStatusController.addListener(_handleShellChanged);
    _profileAppearance = ProfileAppearanceController(
      settings: _settings,
      backend: () => _backend,
      token: () => _adminToken,
      origin: () => _backendBaseUrl,
      owner: () => _ownerUserId,
    )..addListener(_handleShellChanged);
    _profileAppearance.addListener(_lifeRecordsController.connectionChanged);
    _voiceService = VoiceService(settingsStore);
    _deviceController = DeviceController(
      device: _deviceService,
      screen: _screenService,
      backend: () => _backend,
      token: () => _adminToken,
      owner: () => _profileAppearance.presenceGrant?.ownerId ?? _ownerUserId,
      character: () => _currentCharacterId,
      restored: () => _restoreComplete,
      foreground: () =>
          _lifecycle == AppLifecycleState.resumed ||
          _lifecycle == AppLifecycleState.inactive,
    );
    _profileAppearance.addListener(_deviceController.phoneUsage.checkIdentity);
    _capabilitySettings = CapabilitySettingsController(
      settings: _settings,
      device: _deviceService,
      deviceController: _deviceController,
      relay: _relayService,
      chat: () => _chatController,
      garden: () => _gardenController,
      backendBaseUrl: () => _backendBaseUrl,
      extraBackendError: () => _backendError,
    )..addListener(_handleShellChanged);
    _attachments = AttachmentCoordinator(settings: _settings);
    _vaultController = VaultController(
      backend: () => _backend,
      token: () => _adminToken,
    );
    _vaultActions.attach();
    _chatController = ChatController(
      backend: () => _backend,
      token: () => _adminToken,
      settings: _settings,
      relay: _relayService,
      voice: _voiceService,
      stickerEnabled: () => _capabilitySettings.stickerEnabled,
      autoPlayVoice: () => _capabilitySettings.autoPlayVoice,
      deliveryOrigin: () => _backendBaseUrl,
      deliveryOwner: () =>
          _profileAppearance.presenceGrant?.ownerId ?? _ownerUserId,
      deliveryCharId: () => _currentCharacterId,
      resolvePresenceSession: _profileAppearance.ensurePresenceSession,
      presenceBindError: () => _profileAppearance.sessionBindError,
      voiceScope: () => _profileAppearance.voiceScope,
      onSessionInvalidated: _profileAppearance.invalidatePresenceGrant,
      onBeforeRefresh: _sessionActions.ensureSessionReadyForRefresh,
      onCredentialRequest: _vaultController.handleCredentialRequest,
    );
    _voiceInputController = VoiceInputController(
      voice: _voiceService,
      backend: () => _backend,
      token: () => _adminToken,
      presenceGrant: () => _profileAppearance.ensurePresenceSession(),
      scope: () => _profileAppearance.voiceScope,
    );
    _dreamController = DreamController(
      backend: () => _backend,
      token: () => _adminToken,
      charId: () => _currentCharacterId,
    );
    _gardenController = GardenController(
      backend: () => _backend,
      token: () => _adminToken,
      charId: () => _currentCharacterId,
    );
    _diaryController = DiaryController(
      backend: () => _backend,
      token: () => _adminToken,
      charId: () => _currentCharacterId,
    );
    WidgetsBinding.instance.addObserver(this);
    _applySystemUi();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applySystemUi());
    unawaited(_restoreBackendAndStart());
  }

  Future<void> _consumeNotificationOpen() async {
    if (!_hasAdminToken ||
        _profileAppearance.promptAssetsError != null ||
        !await _relayService.consumePendingOpenLatestMessage()) {
      return;
    }
    await _chatController.start();
    await _chatController.catchUpFromNotification();
  }

  Future<void> _restoreBackendAndStart() async {
    unawaited(_themeController.restore());
    unawaited(_personalization.restore());
    await Future.wait([
      _connectionController.restore(),
      _deviceController.restore(),
      _profileAppearance.restore(includeSessionCharacter: false),
      _capabilitySettings.restore(),
    ]);
    unawaited(_profileAppearance.applyActiveCharacterPresentation());
    await _profileAppearance.restoreSessionCharacter();
    _restoreComplete = true;
    if (!mounted) return;
    if (_hasAdminToken) {
      _lifeRecordsController.start();
      await _prepareSessionAndStartSync();
      await _consumeNotificationOpen();
    } else {
      await _sessionActions.applyActiveCharacterPresentation(reloadConversation: false);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(openAdminTokenSettings(required: true)),
      );
    }
  }

  Future<void> _prepareSessionAndStartSync() async {
    if (!_hasAdminToken) return;
    await loadPromptAssets();
    if (!mounted || !_hasAdminToken) return;
    _startBackendSync();
  }

  void _startBackendSync() {
    if (!_hasAdminToken) return;
    unawaited(_chatController.start());
    unawaited(_gardenController.start());
    _deviceController.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    _deviceController.handleAppLifecycle(state);
    if (state == AppLifecycleState.resumed) {
      _lifeRecordsController.start();
      _applySystemUi();
      if (_hasAdminToken) {
        _chatController.resumePolling();
        _vaultActions.presentPendingIfAny();
        unawaited(_consumeNotificationOpen());
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _lifeRecordsController.pause();
      _chatController.pausePolling();
    }
  }

  @override
  Future<void> invalidateIdentity({
    required bool realmChanged,
    bool restartSync = false,
  }) async {
    _backendError = null;
    _gardenController.invalidateForIdentityChange();
    _diaryController.invalidateForIdentityChange();
    _profileStatusController.invalidateForIdentityChange();
    _deviceController.invalidateForIdentityChange();
    _dreamController.invalidateLocalSession(clearSettings: true);
    _routeView.invalidateForIdentityChange();
    await _profileAppearance.invalidateForIdentityChange(
      realmChanged: realmChanged,
    );
    await _chatController.resetForConnectionChange(restart: false);
    if (!mounted) return;
    if (restartSync && _hasAdminToken) {
      await _prepareSessionAndStartSync();
      if (!mounted) return;
      unawaited(_diaryController.load());
      unawaited(_profileStatusController.load());
    }
  }

  @override
  void dispose() {
    _connectionController.removeListener(
      _lifeRecordsController.connectionChanged,
    );
    _lifeRecordsController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _gardenController.dispose();
    _diaryController.dispose();
    _profileAppearance.removeListener(_deviceController.phoneUsage.checkIdentity);
    _deviceController.dispose();
    _voiceInputController.dispose();
    _chatController.dispose();
    _vaultController.dispose();
    _dreamController.dispose();
    _themeController.removeListener(_handleThemeChanged);
    _themeController.dispose();
    _personalization.removeListener(_handleThemeChanged);
    _personalization.dispose();
    _profileStatusController.removeListener(_handleShellChanged);
    _profileStatusController.dispose();
    _profileAppearance.removeListener(_lifeRecordsController.connectionChanged);
    _profileAppearance.removeListener(_handleShellChanged);
    _profileAppearance.dispose();
    _capabilitySettings.removeListener(_handleShellChanged);
    _capabilitySettings.dispose();
    if (_ownsLocaleController) _localeController.dispose();
    _routeView.dispose();
    super.dispose();
  }

  void _handleThemeChanged() {
    if (!mounted) return;
    setState(() {});
    _applySystemUi();
  }

  @override
  void didChangePlatformBrightness() {
    _themeController.updateSystemBrightness();
    _applySystemUi();
  }

  void _handleShellChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _applySystemUi() => applyShellSystemUi(c);

  Future<String?> normalizeBackendBaseUrl(String raw) =>
      _connectionDialogs.normalizeBackendBaseUrl(raw);

  Future<bool> ensureTrustedBackendOrigin(String normalized) =>
      _connectionDialogs.ensureTrustedBackendOrigin(normalized);

  Future<bool> changeBackendBaseUrl(String raw) =>
      _connectionDialogs.changeBackendBaseUrl(raw);

  @override
  Future<void> openAdminTokenSettings({bool required = false}) =>
      _connectionDialogs.openAdminTokenSettings(required: required);

  @override
  Future<void> changeBackgroundNotifications(bool enabled) =>
      _connectionDialogs.changeBackgroundNotifications(enabled);

  @override
  Future<void> changeScreenContextUploadEnabled(bool enabled) =>
      _connectionDialogs.changeScreenContextUploadEnabled(enabled);

  @override
  Future<void> openThemePresetManager({bool? selectingDark}) =>
      _deviceActions.openThemePresetManager(selectingDark: selectingDark);

  @override
  Future<void> openDreamAppearance() => _deviceActions.openDreamAppearance();

  @override
  Future<void> lockScreenNow() => _deviceActions.lockScreenNow();

  @override
  Future<void> requestOrderAssistantPermission() =>
      _deviceActions.requestOrderAssistantPermission();

  @override
  Future<void> openShoppingApp(String target, String label) =>
      _deviceActions.openShoppingApp(target, label);

  @override
  Future<void> showOrderBubble(String target, String label) =>
      _deviceActions.showOrderBubble(target, label);

  // ── W9：语音输入 ──────────────────────────────────────────────────────────

  @override
  Future<String?> startVoiceRecording() => _deviceActions.startVoiceRecording();

  @override
  Future<VoiceInputResult> stopVoiceRecordingAndTranscribe() =>
      _deviceActions.stopVoiceRecordingAndTranscribe();

  String localizeVoiceError(String error) =>
      _deviceActions.localizeVoiceError(error);

  Future<void> pushScreenContextOnce({bool silent = false}) =>
      _deviceActions.pushScreenContextOnce(silent: silent);

  Future<ScreenContextSnapshot?> captureScreenContextForDebug({
    bool silent = false,
  }) => _deviceActions.captureScreenContextForDebug(silent: silent);

  Future<void> pushScreenContextSnapshot(
    ScreenContextSnapshot snapshot, {
    bool silent = false,
  }) => _deviceActions.pushScreenContextSnapshot(snapshot, silent: silent);

  Future<void> pushBehaviorTest(String kind) =>
      _deviceActions.pushBehaviorTest(kind);

  @override
  Future<void> editProfileName() => _deviceActions.editProfileName();

  @override
  Future<void> importProfileAvatar() => _deviceActions.importProfileAvatar();

  @override
  Future<void> resetProfileAvatar() => _deviceActions.resetProfileAvatar();

  @override
  Future<void> importChatBackground({bool night = false}) =>
      _deviceActions.importChatBackground(night: night);

  @override
  Future<void> importDreamBackground() =>
      _deviceActions.importDreamBackground();

  @override
  Future<void> resetDreamBackground() => _deviceActions.resetDreamBackground();

  @override
  Future<void> resetChatBackground({bool night = false}) =>
      _deviceActions.resetChatBackground(night: night);

  Future<void> testBackendConnectivity() =>
      _deviceActions.testBackendConnectivity();

  @override
  void openCapabilityCheck({bool controlsOnly = false}) =>
      _deviceActions.openCapabilityCheck(controlsOnly: controlsOnly);

  static final RegExp _safeOwnerUserIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');
  static final RegExp _safeRelayTopicPattern = RegExp(r'^[a-z0-9/_-]+$');

  @override
  Future<void> openBackendSettings() =>
      _connectionDialogs.openBackendSettings();

  @override
  Future<void> openRelaySettings() => _connectionDialogs.openRelaySettings();

  @override
  Future<void> wakeFromDream() => _sessionActions.wakeFromDream();
  Future<void> _exitDreamAndRoute(
    AppRoute route, {
    bool callBackendExit = true,
  }) => _sessionActions.exitDreamAndRoute(
    route,
    callBackendExit: callBackendExit,
  );
  @override
  Future<void> loadPromptAssets() => _sessionActions.loadPromptAssets();
  @override
  Future<void> selectSessionCharacter(String characterId) =>
      _sessionActions.selectSessionCharacter(characterId);
  late final _sessionActions = ShellSessionActions(this);
  @override
  void openSettings() => _settingsActions.openSettings();
  @override
  VaultController get vaultController => _vaultController;
  @override
  bool get isForeground =>
      _lifecycle == AppLifecycleState.resumed ||
      _lifecycle == AppLifecycleState.inactive;
  @override
  void openVaultPage() => _vaultActions.openVaultPage();

  @override
  void openAttach() => _settingsActions.openAttach();

  Future<void> pickAndUploadFile() => _settingsActions.pickAndUploadFile();

  Future<void> pickAndUploadImages() => _settingsActions.pickAndUploadImages();

  @override
  void pickRoute(AppRoute route) {
    if (_route == AppRoute.dream && route != AppRoute.dream) {
      _scaffoldKey.currentState?.closeDrawer();
      if (_dreamController.entering || _dreamController.transitioning) return;
      if (!_dreamController.hasSession) {
        unawaited(_exitDreamAndRoute(route, callBackendExit: false));
      } else {
        unawaited(_sessionActions.wakeFromDream(destination: route));
      }
      return;
    }
    setState(() => _route = route);
    _scaffoldKey.currentState?.closeDrawer();
    if (route == AppRoute.dream) {
      _dreamController.startPolling();
    } else {
      _dreamController.stopPolling();
    }
    if (route == AppRoute.garden) {
      unawaited(_gardenController.load(silent: true));
    } else if (route == AppRoute.diary) {
      unawaited(_diaryController.load(silent: true));
    }
  }

  @override
  Widget build(BuildContext context) => _routeView.buildShell(context);

  @override
  Widget buildProfile({VoidCallback? onChanged}) =>
      _routeView.buildProfile(onChanged: onChanged);

  Widget buildRouteContent() => _routeView.buildRouteContent();
  @override
  ConnectionController get connectionController => _connectionController;

  @override
  String get backendBaseUrl => _backendBaseUrl;
  @override
  String? get backendError => _backendError;
  @override
  set backendError(String? value) => _backendError = value;
  @override
  String get adminToken => _adminToken;
  @override
  BackendClient get backend => _backend;

  @override
  bool get hasAdminToken => _hasAdminToken;
  @override
  CapabilitySettingsController get capabilitySettings => _capabilitySettings;
  @override
  String get ownerUserId => _ownerUserId;
  @override
  RegExp get safeOwnerUserIdPattern => _safeOwnerUserIdPattern;

  @override
  RegExp get safeRelayTopicPattern => _safeRelayTopicPattern;
  @override
  ThemeController get themeController => _themeController;
  @override
  ProfileAppearanceController get profileAppearance => _profileAppearance;
  @override
  YxPrefs get prefs => _prefs;

  @override
  DeviceController get deviceController => _deviceController;
  @override
  VoiceInputController get voiceInputController => _voiceInputController;

  @override
  ChatController get chatController => _chatController;
  @override
  GardenController get gardenController => _gardenController;
  @override
  String? get currentCharacterId => _currentCharacterId;
  @override
  DeviceControlService get deviceService => _deviceService;

  @override
  DreamController get dreamController => _dreamController;
  @override
  PersonalizationController get personalization => _personalization;
  @override
  LocaleController get localeController => _localeController;
  @override
  ProfileStatusController get profileStatusController =>
      _profileStatusController;
  @override
  RelayStatusService get relayService => _relayService;

  @override
  String get profileDisplayName => _profileDisplayName;

  @override
  AttachmentCoordinator get attachments => _attachments;

  @override
  AppRoute get route => _route;
  @override
  set route(AppRoute value) => _route = value;

  @override
  GlobalKey<ScaffoldState> get scaffoldKey => _scaffoldKey;

  @override
  LifeRecordsController get lifeRecordsController => _lifeRecordsController;

  @override
  DiaryController get diaryController => _diaryController;
  @override
  void invalidateSecondaryViews() => _routeView.invalidateForIdentityChange();
  late final _connectionDialogs = ShellConnectionDialogs(this);
  late final _deviceActions = ShellDeviceActions(this);
  late final _settingsActions = ShellSettingsActions(this);
  late final _vaultActions = ShellVaultActions(this);
  late final _routeView = ShellRouteView(this);
}
