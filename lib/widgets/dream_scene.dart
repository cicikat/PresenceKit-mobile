import '../models/ui_layout.dart';
import '../models/dream_appearance.dart';
import 'dream_flow_surface.dart';
import 'dream_flow_chrome.dart';
import 'conversation_presentation.dart';
import 'moonlit_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/dream_controller.dart';
import '../controllers/dream_rpg_controller.dart';
import '../models/app_models.dart';
import '../l10n/l10n.dart';
import 'chat_widgets.dart';
import 'dream_widgets.dart';
import 'dream_entrance_panel.dart';
import 'dream_rpg_view.dart';
import 'dream_scene_card.dart';
import 'dream_book.dart';
import 'common_widgets.dart';

class DreamPage extends StatelessWidget {
  const DreamPage({
    super.key,
    required this.c,
    this.layout = DreamLayout.classic,
    this.flowSettings = const DreamFlowSettings(),
    this.dark = false,
    this.onRoute,
    required this.prefs,
    required this.profileDisplayName,
    required this.profileAvatarBytes,
    required this.controller,
    required this.onOpenDrawer,
    required this.onWake,
  });

  final ValueChanged<AppRoute>? onRoute;
  final DreamLayout layout;
  final DreamFlowSettings flowSettings;
  final bool dark;
  final YxPalette c;
  final YxPrefs prefs;
  final String profileDisplayName;
  final Uint8List? profileAvatarBytes;
  final DreamController controller;
  final VoidCallback onOpenDrawer;
  final VoidCallback onWake;

  @override
  Widget build(BuildContext context) {
    return DreamFlowSurface(
      layout: layout,
      settings: flowSettings,
      dark: dark,
      child: ConversationPresentation(
        dream: layout,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _build(context),
        ),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final moonlit = layout == DreamLayout.moonlit;
    final flow = isFlowDream(layout);
    final state = controller.state;
    final stats = controller.stats;
    final loadingState = controller.loadingState;
    final entering = controller.entering;
    final sending = controller.sending;
    final error = controller.error;
    final messages = controller.messages;
    final scrollController = controller.scrollController;
    final active = state?.isActive == true;
    final closing = controller.closing;
    final stage = active || closing;
    final busy = entering || controller.transitioning;
    final usable =
        !busy &&
        !controller.waitingForChoice &&
        !closing &&
        !controller.handoffReadOnly;
    final connected = state != null;
    void openBook() => showDreamBook(context, controller, c);
    if (active && !closing && state?.dreamMode == 'rpg') {
      return _RpgDreamHost(
        key: ValueKey((controller.bookGeneration, state?.dreamId)),
        c: c,
        dreamId: state?.dreamId ?? '',
        dreamController: controller,
        profileDisplayName: profileDisplayName,
        onOpenDrawer: onOpenDrawer,
        onWake: onWake,
        onOpenBook: controller.canReadBook ? openBook : null,
      );
    }
    return Stack(
      children: [
        Column(
          children: [
            if (!stage)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: context.l10n.dreamReturn,
                      icon: Icon(Icons.chevron_left_rounded, color: c.ink1),
                      onPressed: busy
                          ? null
                          : () => onRoute != null
                                ? onRoute!(AppRoute.chat)
                                : onOpenDrawer(),
                    ),
                    const Spacer(),
                    if (state?.openingStatus == 'retry')
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        tooltip: '重试开场',
                        onPressed: controller.retryOpening,
                      ),
                    if (state != null && state.sessionFields.isNotEmpty)
                      IconButton(
                        icon: Icon(Icons.tune, color: c.ink1),
                        tooltip: '本场设置',
                        onPressed: busy
                            ? null
                            : () => _sessionSheet(context, controller),
                      ),
                    if (controller.canReadBook)
                      TextButton.icon(
                        onPressed: busy ? null : openBook,
                        icon: const Icon(Icons.auto_stories_outlined, size: 17),
                        label: Text(
                          context.l10n.dreamBook,
                          style: serif(c, 15),
                        ),
                      ),
                    IconButton(
                      onPressed: busy ? null : onOpenDrawer,
                      tooltip: context.l10n.drawerTooltip,
                      icon: Icon(Icons.menu_rounded, color: c.ink1),
                    ),
                  ],
                ),
              )
            else if (flow)
              DreamFlowHeader(
                c: c,
                name: profileDisplayName,
                active: active,
                onMenu: onOpenDrawer,
                onWake: busy || closing ? null : onWake,
              )
            else if (moonlit)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(profileDisplayName, style: serif(c, 18)),
                ),
              )
            else
              Container(
                color: c.characterDeep,
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
                child: Row(
                  children: [
                    YxIconButton(
                      c: c,
                      icon: Icons.menu_rounded,
                      onPressed: onOpenDrawer,
                      onDark: true,
                      tooltip: context.l10n.drawerTooltip,
                    ),
                    const SizedBox(width: 8),
                    YxAvatar(
                      c: c,
                      onDark: true,
                      size: 34,
                      imageBytes: profileAvatarBytes,
                      text: profileDisplayName.characters.firstOrNull ?? "☾",
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.dreamHeaderTitle(profileDisplayName),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: serif(
                              c,
                              18,
                              color: c.characterOn,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              LiveDot(color: active ? c.ok : c.ink4),
                              const SizedBox(width: 6),
                              Text(
                                active
                                    ? context.l10n.dreamInProgress
                                    : context.l10n.dreamReady,
                                style: mono(
                                  c,
                                  9.5,
                                  color: c.characterOn.withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy || closing ? null : onWake,
                      icon: const Icon(Icons.wb_sunny_outlined, size: 15),
                      label: Text(context.l10n.dreamWakeAction),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.characterOn,
                        side: BorderSide(
                          color: c.characterOn.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (closing || controller.transitionFailed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        closing
                            ? context.l10n.dreamClosing
                            : context.l10n.dreamTransitionFailed,
                        style: serif(c, 14),
                      ),
                    ),
                    if (stage)
                      TextButton(
                        onPressed: busy ? null : onWake,
                        child: Text(context.l10n.retryAction),
                      ),
                  ],
                ),
              ),
            Expanded(
              key: const ValueKey('dream-timeline'),
              child: stage
                  ? ListView(
                      controller: scrollController,
                      padding: flow
                          ? const EdgeInsets.fromLTRB(24, 4, 24, 22)
                          : moonlit
                          ? const EdgeInsets.fromLTRB(24, 14, 65, 22)
                          : const EdgeInsets.fromLTRB(12, 14, 12, 22),
                      children: [
                        if (moonlit) MoonlitTitle(c: c),
                        if (flow)
                          DreamFlowTitle(
                            c: c,
                            layout: layout,
                            scene: state!.sceneLabel,
                          ),
                        if (!moonlit && !flow)
                          ExpansionTile(
                            shape: const Border(),
                            collapsedShape: const Border(),
                            title: Text(state!.sceneLabel, style: serif(c, 16)),
                            children: [
                              DreamStateStrip(c: c, state: state),
                              DreamScenarioStrip(
                                c: c,
                                state: state,
                                paceBusy: controller.paceBusy,
                                onChangePace: (mode, paused) => controller
                                    .changePace(mode: mode, paused: paused),
                                onOpenBook: controller.canReadBook
                                    ? openBook
                                    : null,
                              ),
                            ],
                          ),
                        if ((moonlit || flow) && state != null)
                          DreamScenarioStrip(
                            c: c,
                            state: state,
                            paceBusy: controller.paceBusy,
                            onChangePace: (mode, paused) => controller
                                .changePace(mode: mode, paused: paused),
                            onOpenBook: controller.canReadBook
                                ? openBook
                                : null,
                          ),
                        const SizedBox(height: 14),
                        for (final message in messages)
                          if (message.role == 'system')
                            DreamSceneLine(
                              key: ValueKey(message.id),
                              c: c,
                              text: message.text,
                            )
                          else if (message.role == 'you')
                            YouMessage(
                              key: ValueKey(message.id),
                              c: c,
                              time: '',
                              showHeader: false,
                              prefs: prefs.copyWith(
                                fontSize: prefs.dreamChatSize,
                                showChatTime: false,
                              ),
                              text: message.text,
                            )
                          else if (message.segments != null &&
                              message.segments!.isNotEmpty)
                            DreamSegmentedMessage(
                              key: ValueKey(message.id),
                              onRevealStarted: () =>
                                  controller.markRevealStarted(message),
                              onRevealSkipped: () =>
                                  controller.finishReveal(message.id),
                              c: c,
                              time: message.time,
                              prefs: prefs,
                              profileDisplayName: profileDisplayName,
                              profileAvatarBytes: profileAvatarBytes,
                              segments: message.segments!,
                              animate: message.animate,
                            )
                          else
                            DreamSegmentedMessage(
                              key: ValueKey(message.id),
                              onRevealStarted: () =>
                                  controller.markRevealStarted(message),
                              onRevealSkipped: () =>
                                  controller.finishReveal(message.id),
                              c: c,
                              time: message.time,
                              prefs: prefs,
                              profileDisplayName: profileDisplayName,
                              profileAvatarBytes: profileAvatarBytes,
                              segments: [
                                NarrativeSegment(
                                  type: 'say',
                                  text: message.text,
                                ),
                              ],
                              animate: message.animate,
                            ),
                        if (sending)
                          TypingHimMessage(
                            c: c,
                            time: '',
                            showHeader: false,
                            prefs: prefs,
                            profileDisplayName: profileDisplayName,
                            profileAvatarBytes: profileAvatarBytes,
                          ),
                      ],
                    )
                  : DreamEntrance(
                      c: c,
                      name: profileDisplayName,
                      loading: !connected && loadingState,
                      retry: !connected && error != null
                          ? controller.loadState
                          : null,
                      entering: entering,
                      error: error,
                      stats: stats,
                      canEnter: controller.canEnterSelectedMode,
                      enterLabel: controller.selectedMode == 'sandbox'
                          ? context.l10n.dreamFreeEntry
                          : context.l10n.dreamEnterAction,
                      preparation: connected
                          ? DreamModePreparation(
                              c: c,
                              selectedMode: controller.selectedMode,
                              capabilities: controller.capabilities,
                              scenarios: controller.availableStories,
                              selectedScriptId: controller.selectedScriptId,
                              loadingScenarios: controller.loadingScenarios,
                              scenariosError: controller.scenariosError,
                              settings: controller.settings,
                              worlds: controller.worlds,
                              settingsBusy:
                                  controller.loadingSettings ||
                                  controller.savingSettings,
                              settingsError: controller.settingsError,
                              onSelectMode: controller.selectMode,
                              onSelectScript: controller.selectScript,
                              onRetryScenarios: controller.loadScenarios,
                              onUpdatePref: (field, value) {
                                controller.updateSettings(
                                  worldLayer: field == 'world_layer'
                                      ? value
                                      : null,
                                  memoryAccess: field == 'memory_access'
                                      ? value
                                      : null,
                                  boundaryLevel: field == 'boundary_level'
                                      ? value
                                      : null,
                                  lucidMode: field == 'lucid_mode'
                                      ? value
                                      : null,
                                );
                              },
                              onRetrySettings: controller.loadSettings,
                            )
                          : null,
                      onEnter: controller.enter,
                    ),
            ),
            if (stage && controller.waitingForChoice)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                children: [
                  FilledButton(
                    onPressed: busy ? null : controller.resume,
                    child: Text(context.l10n.dreamStayAction),
                  ),
                  TextButton(
                    onPressed: busy ? null : onWake,
                    child: Text(context.l10n.dreamLeaveAction),
                  ),
                ],
              )
            else if (stage &&
                !closing &&
                (error != null ||
                    controller.handoffReadOnly ||
                    controller.handoffChanged))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        error != null
                            ? context.l10n.dreamNetworkRetry
                            : controller.handoffReadOnly
                            ? context.l10n.dreamSyncNeeded
                            : context.l10n.dreamDeliveryCheck,
                        style: serif(c, 13, color: c.ink2),
                      ),
                    ),
                    if (controller.handoffReadOnly || error != null)
                      TextButton(
                        onPressed: loadingState || busy || sending
                            ? null
                            : controller.loadState,
                        child: Text(context.l10n.refreshAction),
                      ),
                  ],
                ),
              ),
            if (stage && state?.sceneCard != null && usable)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .24,
                ),
                child: SingleChildScrollView(
                  primary: false,
                  child: DreamSceneCardView(
                    c: c,
                    card: state!.sceneCard!,
                    busy: sending || controller.sceneCardBusy,
                    notice: controller.sceneNotice,
                    onChoice: controller.submitSceneChoice,
                    onSave: controller.saveSceneCheckpoint,
                  ),
                ),
              ),
            if (stage)
              Offstage(
                key: ValueKey((controller.bookGeneration, state?.dreamId)),
                offstage: controller.waitingForChoice || closing,
                child: DreamComposer(
                  key: const ValueKey('dream-composer'),
                  c: c,
                  sending: sending,
                  prefs: prefs,
                  enabled:
                      active &&
                      usable &&
                      !controller.sceneCardBusy &&
                      !controller.paceBusy,
                  onSend: controller.send,
                  suggestedText: controller.composerDraft,
                  candidate: sending
                      ? null
                      : state?.suggestion?['text'] as String?,
                  suggestedRevision: controller.composerDraftRevision,
                ),
              ),
          ],
        ),
        if (moonlit && stage)
          Positioned(
            right: 12,
            top: 160,
            child: MoonlitHeader(
              c: c,
              name: profileDisplayName,
              onMenu: onOpenDrawer,
              onRoute: onRoute,
              onWake: busy || closing ? null : onWake,
            ),
          ),
      ],
    );
  }
}

class _RpgDreamHost extends StatefulWidget {
  const _RpgDreamHost({
    super.key,
    required this.c,
    required this.dreamId,
    required this.dreamController,
    required this.profileDisplayName,
    required this.onOpenDrawer,
    required this.onWake,
    this.onOpenBook,
  });

  final YxPalette c;
  final String dreamId;
  final DreamController dreamController;
  final String profileDisplayName;
  final VoidCallback onOpenDrawer;
  final VoidCallback onWake;
  final VoidCallback? onOpenBook;

  @override
  State<_RpgDreamHost> createState() => _RpgDreamHostState();
}

class _RpgDreamHostState extends State<_RpgDreamHost> {
  late DreamRpgController _rpg = widget.dreamController.createRpgController();

  @override
  void didUpdateWidget(covariant _RpgDreamHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dreamId != widget.dreamId ||
        !identical(oldWidget.dreamController, widget.dreamController)) {
      _rpg.dispose();
      _rpg = widget.dreamController.createRpgController();
    }
  }

  @override
  void dispose() {
    _rpg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DreamRpgView(
      c: widget.c,
      controller: _rpg,
      suggestion: widget.dreamController.state?.suggestion,
      opening: widget.dreamController.state?.openingStatus,
      refreshDream: () => widget.dreamController.loadState(silent: true),
      retryOpening: widget.dreamController.retryOpening,
      sessionSettings: () => _sessionSheet(context, widget.dreamController),
      profileDisplayName: widget.profileDisplayName,
      onOpenDrawer: widget.onOpenDrawer,
      onWake: widget.onWake,
      onOpenBook: widget.onOpenBook,
    );
  }
}

Future<void> _sessionSheet(
  BuildContext context,
  DreamController controller,
) async {
  final original = controller.state!;
  final generation = controller.bookGeneration;
  final active = original.isActive;
  final mode = active ? original.dreamMode : controller.selectedMode;
  final values = <String, dynamic>{if (!active) ...controller.sessionChoices};
  Map<String, dynamic>? preview;
  final effective = original.sessionSpec?['effective'] as Map? ?? const {};
  bool saving = false;
  String? error;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, redraw) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('本场设置', style: Theme.of(context).textTheme.titleLarge),
                for (final field in original.sessionFields)
                  if ((field['modes'] as List).contains(mode))
                    Builder(
                      builder: (_) {
                        final key = field['key'] as String;
                        final label = field['label'] as String;
                        final value =
                            values[key] ?? (active ? effective[key] : null);
                        if (key == 'relationship_text' &&
                            (values['relationship'] ??
                                    effective['relationship']) !=
                                'custom') {
                          return const SizedBox.shrink();
                        }
                        final options = field['flag'] == true
                            ? {true: '开', false: '关'}
                            : field['options'] as Map?;
                        if (active && field['live'] != true) {
                          return value == null
                              ? const SizedBox.shrink()
                              : ListTile(
                                  title: Text(label),
                                  subtitle: Text(
                                    (options?[value] ?? value).toString(),
                                  ),
                                );
                        }
                        void change(dynamic selected) => redraw(() {
                          preview = null;
                          if (selected == null || selected == '') {
                            values.remove(key);
                          } else {
                            values[key] = selected;
                          }
                        });
                        if (options == null) {
                          return TextFormField(
                            key: ValueKey(key),
                            initialValue: value?.toString(),
                            decoration: InputDecoration(labelText: label),
                            onChanged: change,
                          );
                        }
                        return DropdownButtonFormField<dynamic>(
                          key: ValueKey(key),
                          isExpanded: true,
                          value: value ?? '',
                          decoration: InputDecoration(labelText: label),
                          items: [
                            if (!active)
                              const DropdownMenuItem<dynamic>(
                                value: '',
                                child: Text('沿用开局设置'),
                              ),
                            for (final entry in options.entries)
                              DropdownMenuItem<dynamic>(
                                value: entry.key,
                                child: Text(entry.value.toString()),
                              ),
                          ],
                          onChanged: saving ? null : change,
                        );
                      },
                    ),
                if (!active)
                  TextButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final before = Map<String, dynamic>.of(values);
                            try {
                              final result = await controller.previewSession(
                                before,
                              );
                              if (context.mounted &&
                                  values.toString() == before.toString()) {
                                redraw(() {
                                  preview = result;
                                  error = null;
                                });
                              }
                            } catch (_) {
                              if (context.mounted) {
                                redraw(() => error = '请核对玩法、身份和剧本选择');
                              }
                            }
                          },
                    child: const Text('预览本场'),
                  ),
                if (preview != null)
                  for (final f in original.sessionFields)
                    if ((f['modes'] as List).contains(mode) &&
                        preview![f['key']] != null)
                      Text(
                        "${f['label']} · ${f['options']?[preview![f['key']]] ?? (f['flag'] == true ? (preview![f['key']] == true ? '开' : '关') : preview![f['key']])}",
                      ),
                if (error != null) Text(error!),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (controller.bookGeneration != generation ||
                              controller.state?.dreamId != original.dreamId) {
                            Navigator.pop(context);
                            return;
                          }
                          redraw(() => saving = true);
                          try {
                            if (!active || values.isNotEmpty) {
                              await controller.chooseSession(
                                Map.of(values),
                                original,
                              );
                            }
                            if (context.mounted) Navigator.pop(context);
                          } catch (_) {
                            if (context.mounted) {
                              redraw(() {
                                saving = false;
                                error = '未保存，请重新打开本场设置核对';
                              });
                            }
                          }
                        },
                  child: Text(active ? '下一轮生效' : '用于本场'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
