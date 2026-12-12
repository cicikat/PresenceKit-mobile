import 'package:flutter/foundation.dart';

import '../services/platform_settings_channel.dart';

class NotificationSettingsController extends ChangeNotifier {
  bool? enabled;
  bool selected = false;
  String state = 'unknown';
  bool powerHint = false;
  bool busy = false;
  bool edgeSupported = false;
  bool edgeEnabled = false;
  bool edgePermission = false;
  bool edgeRunning = false;
  bool edgeBusy = false;
  bool edgeFailed = false;
  bool edgeNeedsPermission = false;
  bool bubbleSupported = false;
  bool bubbleEnabled = false;
  bool _quiet = false;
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
        _call<Map>('getNotificationBarStatus'),
        _readOptional('getMessageBubbleStatus'),
        _readOptional('getMessageEdgeStatus'),
      ]);
      if (_disposed || epoch != _epoch) return;
      final bar = values[0] as Map;
      selected = bar['selected'] as bool;
      state = bar['state'] as String;
      enabled = selected && state == 'active' && bar['active'] == true;
      powerHint |= bar['powerHint'] == true;
      final edge = values[2] as Map?;
      edgeSupported = edge?['supported'] == true;
      edgeEnabled = edge?['enabled'] == true;
      edgePermission = edge?['permission'] == true;
      edgeRunning = edge?['running'] == true;
      if (edgePermission) edgeNeedsPermission = false;
      final bubble = values[1] as Map?;
      bubbleSupported = bubble?['supported'] == true;
      bubbleEnabled = bubble?['enabled'] == true;
      _quiet = bubble?['quiet'] == true;
      failed = false;
    } catch (_) {
      if (_disposed || epoch != _epoch) return;
      enabled = null;
      state = 'unknown';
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
      await _call<void>('setBackgroundNotificationsEnabled', {'value': value});
      await refresh();
      if (value && state == 'stopped') {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (!_disposed) await refresh();
      }
      if (selected != value) failed = true;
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

  Future<void> setEdge(bool value) async {
    if (!edgeSupported || edgeBusy || _disposed) return;
    edgeBusy = true;
    edgeFailed = false;
    edgeNeedsPermission = value && !edgePermission;
    notifyListeners();
    try {
      final accepted = await _call<bool>('setMessageEdge', {'enabled': value});
      await refresh();
      if (accepted == true && value && edgeEnabled && !edgeRunning) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (!_disposed) await refresh();
      }
      edgeFailed =
          !edgeNeedsPermission && (accepted != true || edgeEnabled != value);
    } catch (_) {
      await refresh();
      edgeFailed = true;
    } finally {
      edgeBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<Map?> _readOptional(String method) async {
    try {
      return await _call<Map>(method);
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
      bubbleFailed = bubbleEnabled != enabled || _quiet != quiet;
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

  @override
  void dispose() {
    _disposed = true;
    ++_epoch;
    super.dispose();
  }
}
