import 'package:flutter/material.dart';
import '../../models/app_models.dart';
import '../../models/background_status.dart';
import '../../models/capability_status.dart';
import '../../l10n/l10n.dart';
import 'oem_guide_widgets.dart';

String backgroundServiceSubtitle(
  BuildContext context,
  CapabilityStatus status,
) {
  final poll = status.backgroundPollStatus;
  final heartbeat = poll.lastPollAt == null
      ? context.l10n.capabilityLastPollNone
      : context.l10n.capabilityLastPoll(formatCapabilityTime(poll.lastPollAt!));
  final error = poll.lastError == null
      ? context.l10n.capabilityLastErrorNone
      : context.l10n.capabilityLastError(poll.lastError!);
  final service = status.backgroundServiceRunning
      ? context.l10n.capabilityNativeRelayRunning
      : context.l10n.capabilityNativeRelayStopped;
  final pending = poll.pendingCount == null || poll.pendingLimit == null
      ? ''
      : '\n${context.l10n.capabilityPendingDelivery(poll.pendingCount!, poll.pendingLimit!)}';
  return '$service。\n$heartbeat / $error$pending';
}

String notificationGateSubtitle(BuildContext context, CapabilityStatus status) {
  return context.l10n.capabilityNotificationDeliveryPolicy;
}

String overlaySubtitle(BuildContext context, CapabilityStatus status) {
  final base = context.l10n.capabilityOverlaySubtitle;
  final overlayError = status.overlayErrorStatus;
  if (overlayError.lastError == null) return base;
  final at = overlayError.lastErrorAt == null
      ? ''
      : '（${formatCapabilityTime(overlayError.lastErrorAt!)}）';
  return context.l10n.capabilityOverlayLastError(
    base,
    at,
    overlayError.lastError!,
  );
}

String relayConnectionLabel(BuildContext context, RelayConnectionStatus relay) {
  return switch (relay.displayStatus) {
    RelayDisplayStatus.connected => context.l10n.relayConnected,
    RelayDisplayStatus.connecting => context.l10n.relayConnecting,
    RelayDisplayStatus.stopped => context.l10n.relayStopped,
    RelayDisplayStatus.error => context.l10n.relayError,
    RelayDisplayStatus.unconfigured => context.l10n.relayUnconfigured,
  };
}

/// 与 [_relayConnectionLabel] 同源：状态指示灯必须显示同一个五态文案，
/// 不能各自从 connectionStatus/心跳时间独立派生，否则左右会互相矛盾。
Widget relayStatusPill(
  BuildContext context,
  YxPalette c,
  RelayConnectionStatus relay,
) {
  final label = relayConnectionLabel(context, relay);
  return YxStatusPill(
    c: c,
    enabled: relay.displayStatus == RelayDisplayStatus.connected,
    waiting: relay.displayStatus == RelayDisplayStatus.connecting,
    enabledLabel: label,
    disabledLabel: label,
    waitingLabel: label,
  );
}

String relayConnectionSubtitle(BuildContext context, CapabilityStatus status) {
  final relay = status.relayConnectionStatus;
  final delivered = relay.lastDeliveredAt == null
      ? context.l10n.capabilitySignalNone
      : context.l10n.capabilitySignalTime(
          formatCapabilityTime(relay.lastDeliveredAt!),
        );
  final heartbeat = relay.lastHeartbeatAt == null
      ? context.l10n.capabilityHeartbeatNone
      : context.l10n.capabilityHeartbeatTime(
          formatCapabilityTime(relay.lastHeartbeatAt!),
        );
  final error = relay.lastError == null
      ? ''
      : context.l10n.capabilityRelayLastError(relay.lastError!);
  final configurationHint = relay.lastDeliveredAt == null
      ? context.l10n.capabilityRelayConfigWarning
      : '';
  return '${relayConnectionLabel(context, relay)}；$delivered / $heartbeat$error$configurationHint';
}

String formatCapabilityTime(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}
