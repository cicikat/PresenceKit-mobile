import 'capability_status_text.dart';
import 'sheet_header.dart';
import '../../controllers/capability_diagnostics_controller.dart';
import '../../controllers/phone_usage_controller.dart';
// Capability widget split from capability_widgets.dart (Phase 3). Class
// bodies are verbatim; four sheet-internal private widgets were renamed
// public because Dart privates cannot cross libraries.

import 'dart:async';
import 'package:flutter/material.dart';
import '../screen_observation_settings.dart';
import '../ambient_permissions.dart';
import '../phone_ambient_settings.dart';
import '../../app_constants.dart';
import '../../models/app_models.dart';
import '../../models/background_status.dart';
import '../../models/capability_status.dart';
import '../../l10n/l10n.dart';
import '../../models/screen_context.dart';
import '../../widgets/common_widgets.dart';
import 'behavior_test_panels.dart';
import 'diagnostics_cards.dart';
import 'oem_guide_widgets.dart';

class CapabilitySheet extends StatefulWidget {
  const CapabilitySheet({
    super.key,
    required this.c,
    this.controlsOnly = false,
    this.pushCharacter,
    required this.onLoadStatus,
    this.onAmbientChanged,
    this.phoneUsage,
    this.usageCharacter,
    this.onLoadAmbientPolicy,
    this.onSaveAmbientPolicy,
    required this.onRequestNotifications,
    required this.onRequestIgnoreBatteryOptimizations,
    required this.onRequestOverlay,
    required this.onRequestAccessibility,
    required this.onRequestDeviceAdmin,
    required this.onRequestActivityRecognition,
    required this.onToggleBackgroundNotifications,
    required this.onToggleScreenContextUpload,
    required this.onTestBackend,
    required this.onPushScreenContext,
    required this.onCaptureScreenContext,
    required this.onPushCapturedScreenContext,
    required this.onPushBehaviorTest,
    required this.onDebugBackgroundDelivery,
    required this.onLoadBehaviorStatus,
    required this.onFetchDiagnostics,
    required this.onTestPhoneControl,
    required this.onEditBackend,
    required this.historyLoaded,
    required this.loadingHistory,
    required this.historyError,
    required this.gardenLoaded,
    required this.loadingGarden,
    required this.gardenError,
    required this.mobileActive,
    required this.pollingMobile,
    required this.mobileError,
    required this.mobileReceivedCount,
    required this.lastMobileContent,
  });

  final YxPalette c;
  final bool controlsOnly;
  final String? Function()? pushCharacter;
  final Future<CapabilityStatus> Function() onLoadStatus;
  final Future<void> Function(String kind, bool enabled)? onAmbientChanged;
  final Future<Map<String, dynamic>> Function()? onLoadAmbientPolicy;
  final PhoneUsageController? phoneUsage;
  final String Function()? usageCharacter;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>, String?)?
  onSaveAmbientPolicy;
  final Future<void> Function() onRequestNotifications;
  final Future<void> Function() onRequestIgnoreBatteryOptimizations;
  final Future<void> Function() onRequestOverlay;
  final Future<void> Function() onRequestAccessibility;
  final Future<void> Function() onRequestDeviceAdmin;
  final Future<void> Function() onRequestActivityRecognition;
  final Future<void> Function(bool enabled) onToggleBackgroundNotifications;
  final Future<void> Function(bool enabled) onToggleScreenContextUpload;
  final Future<void> Function() onTestBackend;
  final Future<void> Function() onPushScreenContext;
  final Future<ScreenContextSnapshot?> Function() onCaptureScreenContext;
  final Future<void> Function(ScreenContextSnapshot snapshot)
  onPushCapturedScreenContext;
  final Future<void> Function(String kind) onPushBehaviorTest;
  final Future<bool> Function({required String content, String? behaviorJson})
  onDebugBackgroundDelivery;
  final Future<BehaviorDecisionStatus> Function() onLoadBehaviorStatus;
  final Future<BackendDiagnostics> Function() onFetchDiagnostics;
  final Future<PhoneControlDebugResult> Function(String task)
  onTestPhoneControl;
  final VoidCallback onEditBackend;
  final bool historyLoaded;
  final bool loadingHistory;
  final String? historyError;
  final bool gardenLoaded;
  final bool loadingGarden;
  final String? gardenError;
  final bool mobileActive;
  final bool pollingMobile;
  final String? mobileError;
  final int mobileReceivedCount;
  final String? lastMobileContent;

  @override
  State<CapabilitySheet> createState() => _CapabilitySheetState();
}

class _CapabilitySheetState extends State<CapabilitySheet>
    with WidgetsBindingObserver {
  late Future<CapabilityStatus> _statusFuture;
  bool _acting = false;
  bool _developerDiagnostics = false;
  late final _diagnosticState = CapabilityDiagnosticsController(
    loadBehaviorStatus: () => widget.onLoadBehaviorStatus(),
    fetchDiagnostics: () => widget.onFetchDiagnostics(),
    capture: () => widget.onCaptureScreenContext(),
    push: (snapshot) => widget.onPushCapturedScreenContext(snapshot),
    run: (action) => _run(action, refresh: false),
  );
  void _diagnosticsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _statusFuture = widget.onLoadStatus();
    _diagnosticState.addListener(_diagnosticsChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _diagnosticState.removeListener(_diagnosticsChanged);
    _diagnosticState.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  void _refresh() {
    if (!mounted) return;
    final next = widget.onLoadStatus();
    setState(() {
      _statusFuture = next;
    });
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool refresh = true,
  }) async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _acting = false);
        if (refresh) _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.surfaceEdge)),
      ),
      child: FutureBuilder<CapabilityStatus>(
        future: _statusFuture,
        builder: (context, snapshot) {
          final status = snapshot.data;
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.ink4.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                CapabilitySheetHeader(
                  c: c,
                  controlsOnly: widget.controlsOnly,
                  acting: _acting,
                  onRefresh: _refresh,
                ),
                if (snapshot.connectionState == ConnectionState.waiting &&
                    status == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 30, 16, 42),
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: c.character),
                        const SizedBox(height: 14),
                        Text(
                          context.l10n.capabilityLoading,
                          style: mono(c, 12),
                        ),
                      ],
                    ),
                  )
                else if (status == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    child: Text(
                      context.l10n.capabilityUnavailable,
                      style: serif(c, 14),
                    ),
                  )
                else ...[
                  CapabilityRow(
                    c: c,
                    icon: Icons.notifications_active_outlined,
                    title: context.l10n.capabilityNotificationTitle,
                    subtitle: context.l10n.capabilityNotificationSubtitle,
                    enabled: status.notificationsEnabled,
                    actionLabel: status.notificationsEnabled
                        ? context.l10n.enabledStatus
                        : context.l10n.enableAction,
                    onPressed:
                        !widget.controlsOnly || status.notificationsEnabled
                        ? null
                        : () => _run(widget.onRequestNotifications),
                  ),
                  CapabilityRow(
                    c: c,
                    icon: Icons.battery_saver_outlined,
                    title: context.l10n.capabilityBatteryTitle,
                    subtitle: status.ignoringBatteryOptimizations
                        ? context.l10n.capabilityBatteryEnabled
                        : context.l10n.capabilityBatteryDisabled,
                    enabled: status.ignoringBatteryOptimizations,
                    actionLabel: status.ignoringBatteryOptimizations
                        ? context.l10n.authorizedStatus
                        : context.l10n.authorizeAction,
                    onPressed:
                        !widget.controlsOnly ||
                            status.ignoringBatteryOptimizations
                        ? null
                        : () =>
                              _run(widget.onRequestIgnoreBatteryOptimizations),
                  ),
                  if (widget.controlsOnly)
                    OemBackgroundGuide(c: c, appDisplayName: appDisplayName),
                  CapabilityRow(
                    c: c,
                    icon: Icons.picture_in_picture_alt_outlined,
                    title: context.l10n.capabilityOverlayTitle,
                    subtitle: overlaySubtitle(context, status),
                    // 权限已授予不等于弹窗一定成功：部分厂商 ROM 会在实际弹出时
                    // 才拦截，因此这里同时看权限位和最近一次弹窗失败记录。
                    enabled:
                        status.overlayEnabled &&
                        status.overlayErrorStatus.lastError == null,
                    actionLabel: status.overlayEnabled
                        ? context.l10n.enabledStatus
                        : context.l10n.configureAction,
                    onPressed: !widget.controlsOnly || status.overlayEnabled
                        ? null
                        : () => _run(widget.onRequestOverlay),
                  ),
                  CapabilityRow(
                    c: c,
                    icon: Icons.accessibility_new_rounded,
                    title: context.l10n.capabilityAccessibilityTitle,
                    subtitle: context.l10n.capabilityAccessibilitySubtitle,
                    enabled: status.accessibilityEnabled,
                    actionLabel: status.accessibilityEnabled
                        ? context.l10n.enabledStatus
                        : context.l10n.configureAction,
                    onPressed:
                        !widget.controlsOnly || status.accessibilityEnabled
                        ? null
                        : () => _run(widget.onRequestAccessibility),
                  ),
                  if (widget.onAmbientChanged != null)
                    AmbientPermissions(
                      c: c,
                      phoneUsage: widget.phoneUsage,
                      character: widget.usageCharacter,
                      onChanged: widget.onAmbientChanged!,
                      readOnly: !widget.controlsOnly,
                    ),
                  if (widget.onLoadAmbientPolicy != null &&
                      widget.onSaveAmbientPolicy != null)
                    PhoneAmbientSettings(
                      c: c,
                      readOnly: !widget.controlsOnly,
                      load: widget.onLoadAmbientPolicy!,
                      save: widget.onSaveAmbientPolicy!,
                    ),
                  CapabilityRow(
                    c: c,
                    icon: Icons.directions_walk_rounded,
                    title: context.l10n.capabilityActivityRecognitionTitle,
                    subtitle: status.activityRecognitionEnabled
                        ? context.l10n.capabilityActivityRecognitionEnabled
                        : context.l10n.capabilityActivityRecognitionDisabled,
                    enabled: status.activityRecognitionEnabled,
                    actionLabel: status.activityRecognitionEnabled
                        ? context.l10n.enabledStatus
                        : context.l10n.authorizeAction,
                    onPressed:
                        !widget.controlsOnly ||
                            status.activityRecognitionEnabled
                        ? null
                        : () => _run(widget.onRequestActivityRecognition),
                  ),
                  if (!widget.controlsOnly)
                    ScreenObservationSettings(
                      c: c,
                      accessibilityEnabled: status.accessibilityEnabled,
                      readOnly: true,
                    ),
                  CapabilityRow(
                    c: c,
                    icon: Icons.visibility_outlined,
                    title: context.l10n.capabilityScreenContextTitle,
                    subtitle: status.screenContextUploadEnabled
                        ? context.l10n.capabilityScreenContextEnabled
                        : context.l10n.capabilityScreenContextDisabled,
                    enabled: status.screenContextUploadEnabled,
                    actionLabel: status.screenContextUploadEnabled
                        ? context.l10n.enabledStatus
                        : context.l10n.disabledStatus,
                    trailing: !widget.controlsOnly
                        ? null
                        : Switch(
                            value: status.screenContextUploadEnabled,
                            onChanged: _acting
                                ? null
                                : (value) => _run(
                                    () => widget.onToggleScreenContextUpload(
                                      value,
                                    ),
                                  ),
                          ),
                  ),
                  if (widget.controlsOnly)
                    DeveloperDiagnosticsToggle(
                      c: c,
                      enabled: _developerDiagnostics,
                      onChanged: (value) =>
                          setState(() => _developerDiagnostics = value),
                    ),
                  if (widget.controlsOnly)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(context.l10n.notificationSettingsLocation),
                    ),
                  if (widget.controlsOnly && _developerDiagnostics) ...[
                    ScreenContextDebugCard(
                      c: c,
                      snapshot: _diagnosticState.screenSnapshot,
                      acting: _acting,
                      enabled: status.accessibilityEnabled,
                      uploadEnabled: status.screenContextUploadEnabled,
                      onCapture: _diagnosticState.captureScreen,
                      onPush: _diagnosticState.pushScreen,
                    ),
                    BehaviorTestPanel(
                      c: c,
                      acting: _acting,
                      onTest: (kind) =>
                          _run(() => widget.onPushBehaviorTest(kind)),
                    ),
                    PhoneControlTestPanel(
                      c: c,
                      onTest: widget.onTestPhoneControl,
                    ),
                    BackgroundDeliveryTestPanel(
                      c: c,
                      acting: _acting,
                      onTest: (kind) => _run(() async {
                        final spec = BackgroundDeliveryTestSpec.forKind(
                          kind,
                          context.l10n,
                        );
                        await widget.onDebugBackgroundDelivery(
                          content: spec.content,
                          behaviorJson: spec.behaviorJson,
                        );
                      }),
                    ),
                    BehaviorDecisionDebugCard(
                      c: c,
                      status: _diagnosticState.behaviorStatus,
                      error: _diagnosticState.behaviorStatusError,
                      loading: _diagnosticState.loadingBehaviorStatus,
                      onRefresh: _diagnosticState.refreshBehavior,
                    ),
                  ],
                  CapabilityRow(
                    c: c,
                    icon: Icons.screen_lock_portrait_outlined,
                    title: context.l10n.capabilityDeviceAdminTitle,
                    subtitle: context.l10n.capabilityDeviceAdminSubtitle,
                    enabled: status.deviceAdminEnabled,
                    actionLabel: status.deviceAdminEnabled
                        ? context.l10n.enabledStatus
                        : context.l10n.authorizeAction,
                    onPressed: !widget.controlsOnly || status.deviceAdminEnabled
                        ? null
                        : () => _run(widget.onRequestDeviceAdmin),
                  ),
                  if (!widget.controlsOnly) ...[
                    CapabilityRow(
                      c: c,
                      icon: Icons.sync_lock_outlined,
                      title: context.l10n.capabilityBackgroundServiceTitle,
                      subtitle: backgroundServiceSubtitle(context, status),
                      enabled: status.backgroundNotificationsEnabled,
                      actionLabel: status.backgroundNotificationsEnabled
                          ? context.l10n.switchEnabledStatus
                          : context.l10n.disabledStatus,
                      trailing: !widget.controlsOnly
                          ? null
                          : Switch(
                              value: status.backgroundNotificationsEnabled,
                              onChanged: _acting
                                  ? null
                                  : (value) => _run(
                                      () => widget
                                          .onToggleBackgroundNotifications(
                                            value,
                                          ),
                                    ),
                            ),
                    ),
                    SyncStatusSection(c: c, sheet: widget),
                    CapabilityRow(
                      c: c,
                      icon: Icons.cell_tower_outlined,
                      title: context.l10n.capabilityRelayTitle,
                      subtitle: relayConnectionSubtitle(context, status),
                      enabled:
                          status.relayConnectionStatus.displayStatus ==
                          RelayDisplayStatus.connected,
                      actionLabel: relayConnectionLabel(
                        context,
                        status.relayConnectionStatus,
                      ),
                      trailing: relayStatusPill(
                        context,
                        c,
                        status.relayConnectionStatus,
                      ),
                    ),
                    CapabilityRow(
                      c: c,
                      icon: Icons.notifications_paused_outlined,
                      title: context.l10n.capabilityGateTitle,
                      subtitle: notificationGateSubtitle(context, status),
                      enabled: status.notificationGateStatus.testModeEnabled,
                      actionLabel: status.notificationGateStatus.testModeEnabled
                          ? context.l10n.testingStatus
                          : context.l10n.normalStatus,
                    ),
                    CapabilityRow(
                      c: c,
                      icon: Icons.hub_outlined,
                      title: context.l10n.capabilityBackendTitle,
                      subtitle: backendCapabilitySubtitle(context, status),
                      enabled: status.backendReachable,
                      actionLabel: status.backendBusy
                          ? context.l10n.detectingStatus
                          : status.backendReachable
                          ? context.l10n.connectedStatus
                          : context.l10n.detectAction,
                      trailing: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          YxStatusPill(
                            c: c,
                            enabled: status.backendReachable,
                            waiting: status.backendBusy,
                            enabledLabel: context.l10n.connectedStatus,
                            disabledLabel: context.l10n.notConnectedStatus,
                          ),
                          YxIconButton(
                            c: c,
                            icon: Icons.wifi_tethering_rounded,
                            onPressed: _acting
                                ? () {}
                                : () => _run(widget.onTestBackend),
                            tooltip:
                                context.l10n.capabilityDetectBackendTooltip,
                            size: 30,
                          ),
                        ],
                      ),
                    ),
                    BackendDiagnosticsCard(
                      c: c,
                      diagnostics: _diagnosticState.diagnostics,
                      error: _diagnosticState.diagnosticsError,
                      loading: _diagnosticState.loadingDiagnostics,
                      onRefresh: _diagnosticState.refreshDiagnostics,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.surfaceSoft,
                          border: Border.all(color: c.ink4),
                        ),
                        child: Text(
                          status.backendError != null
                              ? context.l10n.capabilityBackendLastError(
                                  status.backendError!,
                                )
                              : context.l10n.capabilityBackendNotice,
                          style: serif(
                            c,
                            13,
                            color: c.ink2,
                          ).copyWith(fontStyle: FontStyle.italic),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
