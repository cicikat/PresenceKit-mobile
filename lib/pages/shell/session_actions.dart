import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/app_models.dart';
import '../../l10n/l10n.dart';
import '../../widgets/dream_widgets.dart';
import 'shell_host.dart';

class ShellSessionActions {
  ShellSessionActions(this.host);
  final SessionHost host;
  Future<void> wakeFromDream({AppRoute destination = AppRoute.chat}) async {
    if (!host.mounted) return;
    final context = host.context;
    final controller = host.dreamController;
    final generation = controller.bookGeneration;
    if (controller.transitioning || controller.entering) return;
    if (controller.closing || controller.state?.dreamMode == 'rpg') {
      await exitDreamAndRoute(destination);
      return;
    }
    if (!controller.hasSession) {
      await exitDreamAndRoute(destination, callBackendExit: false);
      return;
    }
    final result = controller.waitingForChoice
        ? const DreamWakeResult(retained: true, exited: false)
        : await controller.wake();
    if (!context.mounted ||
        generation != controller.bookGeneration ||
        result == null) {
      return;
    }
    if (result.confirmedClosed) {
      if (result.archiveOk == false) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.dreamNotSaved)));
      }
      await exitDreamAndRoute(destination, callBackendExit: false);
      return;
    }
    if (!result.retained) return;
    final stay = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          DreamLeaveDialog(c: host.c, retentionText: result.retentionText),
    );
    if (!context.mounted ||
        generation != controller.bookGeneration ||
        stay == null) {
      return;
    }
    if (stay) {
      await controller.resume();
    } else {
      await exitDreamAndRoute(destination);
    }
  }

  Future<void> exitDreamAndRoute(
    AppRoute route, {
    bool callBackendExit = true,
  }) async {
    if (!host.mounted) return;
    final context = host.context;
    final closed = await host.dreamController.exit(
      callBackendExit: callBackendExit,
    );
    if (context.mounted && closed) host.setState(() => host.route = route);
  }

  Future<void> loadPromptAssets() async {
    if (!host.mounted) return;
    final context = host.context;
    if (!host.hasAdminToken) return;
    await host.profileAppearance.loadPromptAssets();
    if (!context.mounted || host.profileAppearance.promptAssetsError != null) {
      return;
    }
    await applyActiveCharacterPresentation(reloadConversation: false);
  }

  Future<void> ensureSessionReadyForRefresh() async {
    if (!host.mounted || !host.hasAdminToken) return;
    final appearance = host.profileAppearance;
    if (appearance.promptAssetsError != null ||
        !appearance.sessionScopeSupported ||
        appearance.currentCharacterId == null) {
      await loadPromptAssets();
      return;
    }
    final charId = appearance.currentCharacterId;
    if (charId != null &&
        (appearance.grantFor(charId) == null ||
            appearance.sessionBindError == 'session_not_found')) {
      await appearance.ensurePresenceSession(charId: charId, force: true);
    }
  }

  Future<void> selectSessionCharacter(String characterId) async {
    if (!host.mounted) return;
    final context = host.context;
    if (!host.hasAdminToken) return;
    await host.profileAppearance.selectSessionCharacter(characterId);
    if (!context.mounted || host.profileAppearance.promptAssetsError != null) {
      return;
    }
    await applyActiveCharacterPresentation();
  }

  Future<void> applyActiveCharacterPresentation({
    bool reloadConversation = true,
  }) async {
    if (!host.mounted) return;
    final context = host.context;
    final switched = await host.profileAppearance
        .applyActiveCharacterPresentation();
    if (!context.mounted) return;
    if (!switched || !reloadConversation || !host.hasAdminToken) return;
    host.dreamController.invalidateLocalSession(clearSettings: false);
    host.diaryController.clear();
    host.gardenController.clear();
    host.invalidateSecondaryViews();
    unawaited(host.diaryController.load());
    unawaited(host.gardenController.load());
    unawaited(host.profileStatusController.load());
    await host.chatController.resetForConnectionChange();
  }
}
