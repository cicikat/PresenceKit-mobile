import 'package:flutter/services.dart';

import '../../models/app_models.dart';
import '../../models/background_status.dart';
import '../../models/battery_status.dart';
import '../../models/screen_context.dart';
import '../platform_settings_channel.dart';

/// Settings group mixed into `AppSettingsStore` (Phase 2 split of
/// app_settings_store.dart). Method bodies are verbatim; the only edit
/// is `_channelAvailable` -> the internal [channelAvailableInternal]
/// getter declared here and provided by the store core, because Dart
/// privates cannot cross libraries.
mixin CapabilityStateSettings {
  bool get channelAvailableInternal;

  Future<bool> loadScreenContextUploadEnabled() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'getScreenContextUploadEnabled',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> saveScreenContextUploadEnabled(bool value) async {
    if (!channelAvailableInternal) return;
    await PlatformSettingsChannel.channel.invokeMethod<void>(
      'setScreenContextUploadEnabled',
      {'value': value},
    );
  }

  Future<bool> loadBackgroundNotificationsEnabled() async {
    if (!channelAvailableInternal) return false;
    final value = await PlatformSettingsChannel.deliveryCall<bool>(
      'getBackgroundNotificationsEnabled',
    );
    if (value == null) throw const FormatException('missing notification setting');
    return value;
  }

  Future<void> saveBackgroundNotificationsEnabled(bool value) async {
    if (!channelAvailableInternal) return;
    await PlatformSettingsChannel.channel.invokeMethod<void>(
      'setBackgroundNotificationsEnabled',
      {'value': value},
    );
  }

  Future<void> startBackgroundNotifications() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'startBackgroundNotifications',
      );
    } on PlatformException {
      // Ignore here; the app will reconnect when it returns to foreground.
    }
  }

  Future<bool> consumePendingOpenLatestMessage() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'consumePendingOpenLatestMessage',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> saveSeenMobileMessageIds(
    List<String> ids, {
    String? origin,
    String? owner,
  }) async {
    if (!channelAvailableInternal) return;
    await PlatformSettingsChannel.deliveryCall<void>(
      'setSeenMobileMessageIds',
      {
        'ids': ids,
        if (origin != null) 'origin': origin,
        if (owner != null) 'owner': owner,
      },
    );
  }

  Future<void> bindMobileDeliveryScope({String? origin, String? owner}) async {
    if (!channelAvailableInternal) return;
    await PlatformSettingsChannel.deliveryCall<void>(
      'bindMobileDeliveryScope',
      {'origin': origin, 'owner': owner},
    );
  }

  /// Persists complete poll items under the shared origin+owner
  /// cursor so ack can advance without dropping them.
  Future<void> stashPendingMobileEnvelopes(
    List<Map<String, dynamic>> items, {
    String? origin,
    String? owner,
  }) async {
    if (!channelAvailableInternal || items.isEmpty) return;
    await PlatformSettingsChannel.deliveryCall<void>(
      'stashPendingMobileEnvelopes',
      {'items': items, 'origin': origin, 'owner': owner},
    );
  }

  Future<List<String>> consumePendingMobileContents() async {
    final envelopes = await consumePendingMobileEnvelopes();
    return envelopes
        .map((envelope) => envelope.content)
        .where((text) => text.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<List<PendingMobileEnvelope>> consumePendingMobileEnvelopes({
    String? origin,
    String? owner,
    String? charId,
  }) async {
    if (!channelAvailableInternal) return const [];
    final values = await PlatformSettingsChannel.deliveryCall<List<dynamic>>(
      'consumePendingMobileEnvelopes',
      {'origin': origin, 'owner': owner, 'charId': charId},
    );
    return [
      for (final value in values ?? const [])
        if (value is Map)
          PendingMobileEnvelope.fromJson(Map<String, dynamic>.from(value)),
    ];
  }

  Future<List<PendingMobileEnvelope>> peekPendingMobileEnvelopes({
    String? origin,
    String? owner,
    String? charId,
  }) async {
    if (!channelAvailableInternal) return const [];
    final values = await PlatformSettingsChannel.deliveryCall<List<dynamic>>(
      'peekPendingMobileEnvelopes',
      {'origin': origin, 'owner': owner, 'charId': charId},
    );
    return [
      for (final value in values ?? const [])
        if (value is Map)
          PendingMobileEnvelope.fromJson(Map<String, dynamic>.from(value)),
    ];
  }

  Future<void> ackPendingMobileEnvelopes(
    List<PendingMobileEnvelope> items, {
    String? origin,
    String? owner,
    String? charId,
  }) async {
    if (!channelAvailableInternal || items.isEmpty) return;
    await PlatformSettingsChannel.deliveryCall<int>(
      'ackPendingMobileEnvelopes',
      {
        'origin': origin,
        'owner': owner,
        'charId': charId,
        'items': [
          for (final item in items) {'id': item.id, 'seq': item.seq},
        ],
      },
    );
  }

  Future<List<String>> loadSeenMobileMessageIds() async {
    if (!channelAvailableInternal) return const [];
    final values = await PlatformSettingsChannel.deliveryCall<List<dynamic>>(
      'getSeenMobileMessageIds',
    );
    return values?.map((value) => value.toString()).toList(growable: false) ??
        const [];
  }

  Future<int?> loadLastAckedMobileSeq() async {
    if (!channelAvailableInternal) return null;
    return await PlatformSettingsChannel.deliveryCall<int>(
      'getLastAckedMobileSeq',
    );
  }

  Future<void> saveLastAckedMobileSeq(
    int value, {
    String? origin,
    String? owner,
  }) async {
    if (!channelAvailableInternal) return;
    await PlatformSettingsChannel.deliveryCall<void>('setLastAckedMobileSeq', {
      'value': value,
      if (origin != null) 'origin': origin,
      if (owner != null) 'owner': owner,
    });
  }

  Future<bool> debugBackgroundDelivery({
    required String content,
    String? behaviorJson,
  }) async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'debugBackgroundDelivery',
            {'content': content, 'behavior': behaviorJson ?? ''},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> stopBackgroundNotifications() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'stopBackgroundNotifications',
      );
    } on PlatformException {
      // Ignore here; stopping is best-effort across Android versions.
    }
  }

  Future<bool> areNotificationsEnabled() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'areNotificationsEnabled',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestNotificationPermission() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestNotificationPermission',
      );
    } on PlatformException {
      // The user can still open Android notification settings manually.
    }
  }

  Future<bool> isBackgroundNotificationServiceRunning() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'isBackgroundNotificationServiceRunning',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  // Additive pendingCount/pendingLimit are parsed by BackgroundPollStatus.
  Future<BackgroundPollStatus> loadBackgroundPollStatus() async {
    if (!channelAvailableInternal) return const BackgroundPollStatus();
    try {
      final raw = await PlatformSettingsChannel.channel
          .invokeMethod<Map<dynamic, dynamic>>('getBackgroundPollStatus');
      return BackgroundPollStatus.fromPlatform(raw);
    } on PlatformException {
      return const BackgroundPollStatus();
    }
  }

  Future<RelayConnectionStatus> loadRelayConnectionStatus() async {
    if (!channelAvailableInternal) return const RelayConnectionStatus();
    try {
      final raw = await PlatformSettingsChannel.channel
          .invokeMethod<Map<dynamic, dynamic>>('getRelayConnectionStatus');
      return RelayConnectionStatus.fromPlatform(raw);
    } on PlatformException {
      return const RelayConnectionStatus();
    }
  }

  Future<OverlayErrorStatus> loadLastOverlayError() async {
    if (!channelAvailableInternal) return const OverlayErrorStatus();
    try {
      final raw = await PlatformSettingsChannel.channel
          .invokeMethod<Map<dynamic, dynamic>>('getLastOverlayError');
      return OverlayErrorStatus.fromPlatform(raw);
    } on PlatformException {
      return const OverlayErrorStatus();
    }
  }

  Future<NotificationGateStatus> loadNotificationGateStatus() async {
    if (!channelAvailableInternal) return const NotificationGateStatus();
    try {
      final raw = await PlatformSettingsChannel.channel
          .invokeMethod<Map<dynamic, dynamic>>('getNotificationGateStatus');
      return NotificationGateStatus.fromPlatform(raw);
    } on PlatformException {
      return const NotificationGateStatus();
    }
  }

  Future<void> setNotificationTestMode(bool value) async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'setNotificationTestMode',
        {'value': value},
      );
    } on PlatformException {
      // Test mode is optional; keep normal notification gates on failure.
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!channelAvailableInternal) return true;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestIgnoreBatteryOptimizations',
      );
    } on PlatformException {
      // Some OEM builds only expose their own battery-management settings.
    }
  }

  Future<bool> canDrawOverlays() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'canDrawOverlays',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestOverlayPermission() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestOverlayPermission',
      );
    } on PlatformException {
      // The user can still open Android settings manually.
    }
  }

  Future<bool> showFloatingBubble() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'showFloatingBubble',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> showOrderBubble(String target) async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'showOrderBubble',
            {'target': target},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> hideFloatingBubble() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'hideFloatingBubble',
      );
    } on PlatformException {
      // Optional system overlay; ignore failures here.
    }
  }

  Future<bool> isDeviceAdminActive() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'isDeviceAdminActive',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestDeviceAdmin() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestDeviceAdmin',
      );
    } on PlatformException {
      // The user can still open Android settings manually.
    }
  }

  Future<bool> lockScreen() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'lockScreen',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> isAccessibilityServiceEnabled() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'isAccessibilityServiceEnabled',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestAccessibilityPermission() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestAccessibilityPermission',
      );
    } on PlatformException {
      // The user can still open Android settings manually.
    }
  }

  Future<ScreenContextSnapshot?> captureScreenContext() async {
    if (!channelAvailableInternal) return null;
    try {
      final raw = await PlatformSettingsChannel.channel
          .invokeMethod<Map<dynamic, dynamic>>('captureScreenContext');
      if (raw == null) return null;
      return ScreenContextSnapshot.fromPlatform(raw);
    } on PlatformException {
      return null;
    }
  }

  Future<ScreenContextSnapshot?> captureScreenContextForUpload() async {
    if (!channelAvailableInternal) return null;
    try {
      final raw = await PlatformSettingsChannel.channel
          .invokeMethod<Map<dynamic, dynamic>>('captureScreenContextForUpload');
      if (raw == null) return null;
      return ScreenContextSnapshot.fromPlatform(raw);
    } on PlatformException {
      return null;
    }
  }

  Future<bool> openShoppingApp(String target) async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'openShoppingApp',
            {'target': target},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  // ── W9：语音输入 ────────────────────────────────────────────────────────────

  Future<bool> hasRecordAudioPermission() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'hasRecordAudioPermission',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestRecordAudioPermission() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestRecordAudioPermission',
      );
    } on PlatformException {
      // 用户仍可去系统设置手动授权。
    }
  }

  /// 开始录音，返回是否成功启动（已有一段在录时返回 false）。
  Future<bool> startVoiceRecording() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'startVoiceRecording',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// 停止录音，返回本机 m4a 文件路径；调用方读取上传后应自行删除该文件。
  /// 未在录音或停止失败时返回 null。
  Future<String?> stopVoiceRecording() async {
    if (!channelAvailableInternal) return null;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<String>(
        'stopVoiceRecording',
      );
    } on PlatformException {
      return null;
    }
  }

  /// 取消录音（用户中途放弃），丢弃已录内容，不返回文件。
  Future<void> cancelVoiceRecording() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'cancelVoiceRecording',
      );
    } on PlatformException {
      // 忽略——最坏情况是留一个孤儿缓存文件，下次录音会被覆盖或由系统清理缓存目录。
    }
  }

  // ── W9：传感器上报 ──────────────────────────────────────────────────────────

  Future<int?> readBatteryPercent() async {
    if (!channelAvailableInternal) return null;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<int>(
        'readBatteryPercent',
      );
    } on PlatformException {
      return null;
    }
  }

  /// 电量 + 充电状态。任一字段读不到就留 null，不代为填 false。
  Future<BatteryStatus> readBatteryStatus() async {
    if (!channelAvailableInternal) return const BatteryStatus();
    try {
      final reply = await PlatformSettingsChannel.channel
          .invokeMapMethod<Object?, Object?>('readBatteryStatus');
      if (reply == null) return const BatteryStatus();
      return BatteryStatus.fromChannel(reply);
    } on PlatformException {
      return const BatteryStatus();
    } on MissingPluginException {
      return const BatteryStatus();
    }
  }

  Future<bool> hasActivityRecognitionPermission() async {
    if (!channelAvailableInternal) return false;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<bool>(
            'hasActivityRecognitionPermission',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestActivityRecognitionPermission() async {
    if (!channelAvailableInternal) return;
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestActivityRecognitionPermission',
      );
    } on PlatformException {
      // 用户仍可去系统设置手动授权。
    }
  }

  /// 今日步数（按本机 baseline 换算）；权限未开启、传感器不存在或读取超时均返回 null。
  Future<int?> readTodaySteps() async {
    if (!channelAvailableInternal) return null;
    try {
      return await PlatformSettingsChannel.channel.invokeMethod<int>(
        'readTodaySteps',
      );
    } on PlatformException {
      return null;
    }
  }
}
