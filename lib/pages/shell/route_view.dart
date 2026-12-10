import '../../controllers/conversation_calendar_controller.dart';
import '../../controllers/activity_controller.dart';
import '../../widgets/reference_layout_shell.dart';
import '../../models/dream_appearance.dart';
import '../../models/ui_layout.dart';
import '../../widgets/moonlit_scene.dart';
import '../../widgets/conversation_calendar_widgets.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/life_records_widgets.dart';
import '../../models/app_models.dart';
import '../../widgets/scene_background.dart';
import '../../l10n/l10n.dart';
import '../../widgets/activity_widgets.dart';
import '../../widgets/chat_widgets.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/diary_widgets.dart';
import '../../widgets/drawer_widgets.dart';
import '../../widgets/dream_widgets.dart';
import '../../widgets/garden_widgets.dart';
import '../../widgets/profile_widgets.dart';
import '../../controllers/studio_controller.dart';
import '../../controllers/capability_status_controller.dart';
import '../../controllers/memory_controller.dart';
import '../../widgets/life_hub_page.dart';
import '../../widgets/life_section_shell.dart';
import '../../widgets/personalization_widgets.dart';
import '../../widgets/studio/studio_hub_page.dart';
import '../../widgets/wujian_bottom_nav.dart';

import 'shell_host.dart';

class ShellRouteView {
  ShellRouteView(this.host);
  final RouteHost host;

  // This view is the sole owner of the two controllers below: they are
  // created lazily on first use and released by [dispose], which the
  // owning State calls from its own dispose. Neither controller holds
  // timers or subscriptions; dispose only releases their listener lists.
  StudioController? _studioController;
  StudioController get studioController => _studioController ??= StudioController(
    backend: () => host.backend,
    token: host.requireAdminToken,
    charId: () => host.currentCharacterId,
    sessionId: () async =>
        host.profileAppearance.grantFor(host.currentCharacterId)?.sessionId,
    loadDiaryEntry: (date) => host.diaryController.loadEntry(date),
  );

  MemoryController? _memoryController;
  MemoryController get memoryController => _memoryController ??= MemoryController(
    backend: () => host.backend,
    token: () => host.adminToken,
    charId: () => host.currentCharacterId,
    ownerId: () => host.ownerUserId,
    resolveSession: host.profileAppearance.ensurePresenceSession,
    loadDiaryList: () async {
      if (!host.diaryController.loaded && !host.diaryController.loading) {
        await host.diaryController.load(silent: true);
      }
      return host.diaryController.entries;
    },
  );

  CapabilityStatusController? _capabilityStatusController;
  CapabilityStatusController get capabilityStatusController =>
      _capabilityStatusController ??= CapabilityStatusController(
        backend: () => host.backend,
        token: host.requireAdminToken,
      );

  void invalidateForIdentityChange() {
    _studioController?.invalidateForIdentityChange();
    _memoryController?.invalidateForIdentityChange();
  }

  /// Releases the controllers this view created. Safe to call when they
  /// were never created (nothing is instantiated just to be disposed)
  /// and safe to call more than once.
  void dispose() {
    _studioController?.dispose();
    _studioController = null;
    _memoryController?.dispose();
    _memoryController = null;
    _capabilityStatusController?.dispose();
    _capabilityStatusController = null;
  }
  Widget buildProfile({VoidCallback? onChanged}) {
    return ProfileSettingsContent(
      c: host.c,
      promptAssets: host.profileAppearance.promptAssets,
      sessionCharacterId: host.profileAppearance.currentCharacterId,
      loadingPromptAssets: host.profileAppearance.loadingPromptAssets,
      savingPromptAssets: host.profileAppearance.savingPromptAssets,
      promptAssetsError: host.profileAppearance.promptAssetsError,
      sessionBindError: host.profileAppearance.sessionBindError,
      bindingPresenceSession: host.profileAppearance.bindingPresenceSession,
      onSelectCharacter: (value) async {
        final pending = host.selectSessionCharacter(value);
        onChanged?.call();
        await pending;
        onChanged?.call();
        await host.profileStatusController.load();
      },
      onReloadPromptAssets: () async {
        await host.loadPromptAssets();
        onChanged?.call();
      },
      activityCurrent: host.profileStatusController.activityCurrent,
      moodState: host.profileStatusController.moodState,
      loadingStatusSnapshot: host.profileStatusController.loading,
      statusSnapshotLastSuccessfulAt:
          host.profileStatusController.lastSuccessfulAt,
      statusSnapshotError: host.profileStatusController.error,
      onReloadStatusSnapshot: () =>
          unawaited(host.profileStatusController.load()),
    );
  }

  Widget buildRoute() => ReferenceLayoutShell(
    layout: host.themeController.dailyLayout,
    route: host.route,
    c: host.c,
    name: host.profileDisplayName,
    onRoute: host.pickRoute,
    connected:
        host.chatController.mobileActive &&
        host.chatController.mobileError == null,
    avatarBytes: host.profileAppearance.profileAvatarBytes,
    userName: host.personalization.name,
    userAvatarBytes: host.personalization.avatar,
    onDetails: () => showChatDeliveryDetails(host.context, host.chatController),
    onSettings: host.openSettings,
    onToggleTheme: () => unawaited(host.themeController.toggleMode()),
    dark: host.themeController.isDark,
    onMenu: () => host.scaffoldKey.currentState?.openDrawer(),
    child: LifeSectionShell.contains(host.route)
        ? LifeSectionShell(
            c: host.c,
            route: host.route,
            onRoute: host.pickRoute,
            child: KeyedSubtree(
              key: PageStorageKey((host.backend.baseUrl, host.ownerUserId, host.currentCharacterId, host.route)),
              child: buildRouteContent(),
            ),
          )
        : buildRouteContent(),
  );

  Widget buildRouteContent() {
    switch (host.route) {
      case AppRoute.conversationCalendar:
        return ConversationCalendarPage(
          c: host.c,
          palette: host.prefs.calendarPalette,
          name: host.profileDisplayName,
          characterId: host.currentCharacterId,
          sessionId: host.profileAppearance
              .grantFor(host.currentCharacterId)
              ?.sessionId,
          createController: () => ConversationCalendarController(
            backend: () => host.backend,
            token: () => host.adminToken,
            character: () => host.currentCharacterId,
            sessionId: () => host.profileAppearance
                .grantFor(host.currentCharacterId)
                ?.sessionId,
          ),
          token: host.adminToken,
          onBack: () => host.setState(() => host.route = AppRoute.chat),
        );
      case AppRoute.lifeRecords:
        return LifeRecordsPage(
          c: host.c,
          controller: host.lifeRecordsController,
          onBack: () => host.setState(() => host.route = AppRoute.chat),
        );
      case AppRoute.chat:
        return ChatScene(
          key: const ValueKey('chat'),
          externalHeader: true,
          layout: host.themeController.dailyLayout,
          userName: host.personalization.name,
          userAvatar: host.personalization.avatar,
          onRoute: host.pickRoute,
          c: host.c,
          dark: host.themeController.isDark,
          prefs: host.prefs,
          profileDisplayName: host.profileDisplayName,
          profileAvatarBytes: host.profileAppearance.profileAvatarBytes,
          controller: host.chatController,
          onOpenDrawer: () => host.scaffoldKey.currentState?.openDrawer(),
          onOpenSettings: host.openSettings,
          onOpenAttach: host.openAttach,
          onToggleTheme: () => unawaited(host.themeController.toggleMode()),
          onLockNow: () => unawaited(host.lockScreenNow()),
          onOpenOrderAccessibility: () =>
              unawaited(host.requestOrderAssistantPermission()),
          onOpenMeituan: () => unawaited(
            host.openShoppingApp('meituan', host.context.l10n.meituanName),
          ),
          onOpenTaobao: () => unawaited(
            host.openShoppingApp('taobao', host.context.l10n.taobaoName),
          ),
          onShowOrderBubble: () => unawaited(
            host.showOrderBubble('meituan', host.context.l10n.meituanName),
          ),
          onVoiceRecordStart: host.startVoiceRecording,
          onVoiceRecordStop: host.stopVoiceRecordingAndTranscribe,
          onVoiceRecordCancel: () =>
              unawaited(host.voiceInputController.cancel()),
        );
      case AppRoute.dream:
        return DreamPage(
          key: const ValueKey('dream'),
          onRoute: host.pickRoute,
          layout: host.themeController.dreamLayout,
          dark: host.themeController.isDark,
          flowSettings: isFlowDream(host.themeController.dreamLayout)
              ? host.themeController.dreamAppearance
                    .active(host.themeController.dreamLayout)
                    .flow
              : const DreamFlowSettings(),
          c: host.c,
          prefs: host.prefs,
          profileDisplayName: host.profileDisplayName,
          profileAvatarBytes: host.profileAppearance.profileAvatarBytes,
          controller: host.dreamController,
          onOpenDrawer: () => host.scaffoldKey.currentState?.openDrawer(),
          onWake: host.wakeFromDream,
        );
      case AppRoute.diary:
        return DiaryPage(
          key: const ValueKey('diary'),
          c: host.c,
          profileDisplayName: host.profileDisplayName,
          controller: host.diaryController,
          onBack: () => host.setState(() => host.route = AppRoute.chat),
        );
      case AppRoute.garden:
        return GardenPage(
          key: const ValueKey('garden'),
          c: host.c,
          profileDisplayName: host.profileDisplayName,
          controller: host.gardenController,
          onBack: () => host.setState(() => host.route = AppRoute.chat),
        );
      case AppRoute.studio:
        return StudioHubPage(
          key: const ValueKey('studio'),
          c: host.c,
          controller: studioController,
        );
      case AppRoute.lifeHub:
        return LifeHubPage(
          key: const ValueKey('life'),
          c: host.c,
          onRoute: host.pickRoute,
          moodSummary: host.profileStatusController.moodState?.current ?? '',
          memoryController: memoryController,
        );
      case AppRoute.activity:
        return ActivityHomePage(
          key: const ValueKey('activity'),
          c: host.c,
          backend: ActivityController(host.backend),
          requireToken: host.requireAdminToken,
          mcpController: capabilityStatusController,
          onBack: () => host.setState(() => host.route = AppRoute.chat),
        );
    }
  }

  Widget buildShell(BuildContext context) {
    final c = host.c;
    AppTypography.family = host.personalization.family;
    AppTypography.scale = host.personalization.themeSize / 16;
    final conversation =
        host.route == AppRoute.chat || host.route == AppRoute.dream;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: c.surface.computeLuminance() < .2
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: conversation ? Colors.black : c.surface,
        systemNavigationBarIconBrightness:
            conversation || host.themeController.isDark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: SceneBackground(
        bytes: host.route == AppRoute.chat
            ? (host.themeController.isDark
                  ? host.prefs.nightChatBackground
                  : host.prefs.chatBackground)
            : host.route == AppRoute.dream
            ? host.prefs.dreamBackground
            : null,
        color: c.surface,
        blur: host.route == AppRoute.chat ? host.prefs.chatBackgroundBlur : 0,
        darken: host.route == AppRoute.dream,
        child: LayoutBackdrop(
          c: c,
          window:
              host.route != AppRoute.dream &&
              (host.themeController.dailyLayout == DailyLayout.reverie ||
                  host.themeController.dailyLayout == DailyLayout.noir),
          moonlit:
              host.route == AppRoute.dream &&
              host.themeController.dreamLayout == DreamLayout.moonlit &&
              host.prefs.dreamBackground == null,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            key: host.scaffoldKey,
            drawer: YxDrawer(
              personalization: host.personalization,
              c: c,
              connected:
                  host.chatController.mobileActive &&
                  host.chatController.mobileError == null,
              onRoute: host.pickRoute,
              onOpenSettings: host.openSettings,
              onOpenAppearance: host.openSettings,
              onOpenProfileEditor: () => UserDrawerHeader(
                c: c,
                controller: host.personalization,
              ).edit(host.context, false),
            ),
            body: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              color: Colors.transparent,
              child: SafeArea(
                top: false,
                bottom: false,
                child: Column(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: buildRoute(),
                      ),
                    ),
                    // Work order H: while the keyboard is open the bottom
                    // navigation collapses away so only the composer sits
                    // above the keyboard; it grows back when it closes.
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.topCenter,
                      child:
                          WujianBottomNav.showsFor(host.route) &&
                              MediaQuery.viewInsetsOf(context).bottom == 0
                          ? WujianBottomNav(
                              c: c,
                              route: host.route,
                              onRoute: host.pickRoute,
                            )
                          : const SizedBox(width: double.infinity, height: 0),
                    ),
                    BottomSystemInset(
                      color: conversation ? Colors.black : c.surface,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
