import 'package:flutter/foundation.dart';

import '../services/platform_settings_channel.dart';

/// A read model of the existing native notification preferences. No second
/// persistent setting: FCM and compatibility reception remain mutually exclusive.
class NotificationSettingsController extends ChangeNotifier {
  bool? enabled;
  bool permission = false;
  bool compatibility = false;
  bool fcm = false;
  bool busy = false;
  bool bubbleSupported = false;
  bool bubbleEnabled = false;
  bool bubbleQuiet = false;
  bool bubbleBusy = false;
  bool bubbleFailed = false;
  bool failed = false;
  bool _disposed = false;
  int _epoch = 0;

  Future<T?> _call<T>(String method, [Object? args]) =>
      PlatformSettingsChannel.deliveryCall<T>(method, args);

  Future<void> refresh() async {
    final epoch = ++_epoch;
    try {
      if (!PlatformSettingsChannel.available) {
        throw StateError('native notification settings unavailable');
      }
      final values = await Future.wait<Object?>([
        _call<bool>('getBackgroundNotificationsEnabled'),
        _call<Map>('getFcmPushStatus'),
        _call<bool>('areNotificationsEnabled'),
        _readBubble(),
      ]);
      if (_disposed || epoch != _epoch) return;
      if (values[0] is! bool || values[1] is! Map || values[2] is! bool) {
        throw const FormatException('missing notification settings');
      }
      compatibility = values[0] as bool;
      fcm = (values[1] as Map)['enabled'] == true;
      enabled = compatibility || fcm;
      permission = values[2] as bool;
      final bubble = values[3] as Map?;
      bubbleSupported = bubble?['supported'] == true;
      bubbleEnabled = bubble?['enabled'] == true;
      bubbleQuiet = bubble?['quiet'] == true;
      failed = false;
    } catch (_) {
      if (_disposed || epoch != _epoch) return;
      failed = true;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (busy || _disposed || enabled == null) return;
    busy = true;
    failed = false;
    ++_epoch;
    notifyListeners();
    try {
      if (!value && fcm) {
        await _call<void>('setFcmPushEnabled', {'enabled': false});
      }
      await _call<void>('setBackgroundNotificationsEnabled', {'value': value});
      // Re-read confirmed preferences before leaving for the Android permission UI.
      await refresh();
      if (value && !permission) {
        await _call<void>('requestNotificationPermission');
      }
    } catch (_) {
      // Native operations can partially succeed. Read the actual selection and
      // retain an error even when that read succeeds; never claim save success.
      await refresh();
      failed = true;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<Map?> _readBubble() async {
    try {
      return await _call<Map>('getMessageBubbleStatus');
    } catch (_) {
      return null;
    }
  }

  Future<void> setBubble(bool enabled, bool quiet) async {
    if (!bubbleSupported || bubbleBusy || _disposed) return;
    bubbleBusy = true;
    bubbleFailed = false;
    notifyListeners();
    try {
      await _call<void>('setMessageBubble', {
        'enabled': enabled,
        'quiet': quiet,
      });
      await refresh();
      bubbleFailed = bubbleEnabled != enabled || bubbleQuiet != quiet;
    } catch (_) {
      await refresh();
      bubbleFailed = true;
    } finally {
      bubbleBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> openBubbleSettings() async {
    try {
      await _call<void>('openMessageBubbleSettings');
    } catch (_) {
      bubbleFailed = true;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> requestPermission() async {
    try {
      await _call<void>('requestNotificationPermission');
    } catch (_) {
      failed = true;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++_epoch;
    super.dispose();
  }
}
