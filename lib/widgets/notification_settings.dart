import 'package:flutter/material.dart';

import '../controllers/notification_settings_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'settings_editor_widgets.dart';

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({
    super.key,
    required this.c,
    required this.onSignIn,
    required this.onChanged,
  });

  final YxPalette c;
  final Future<void> Function() onSignIn;
  final Future<void> Function() onChanged;

  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings>
    with WidgetsBindingObserver {
  final _controller = NotificationSettingsController();
  bool _syncFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readStatus();
  }

  Future<void> _readStatus() async {
    await _controller.refresh();
    if (mounted && _controller.state == 'stopped') {
      // Android may not have delivered onStartCommand by the first resumed frame.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (mounted && !_controller.busy) await _controller.refresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    await _readStatus();
    if (mounted) await _syncPreferences();
  }

  Future<void> _syncPreferences() async {
    try {
      await widget.onChanged();
      if (mounted) setState(() => _syncFailed = false);
    } catch (_) {
      if (mounted) setState(() => _syncFailed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final l = context.l10n;
      final active = _controller.enabled;
      final needsLogin = _controller.state == 'credential';
      final subtitle = switch (_controller.state) {
        'unknown' => l.notificationSettingsUnknown,
        'credential' => l.notificationBarSignIn,
        'permission' || 'channel' => l.notificationBarGrantAccess,
        'stopped' => l.notificationBarRestart,
        _ => '',
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsRow(
            c: widget.c,
            title: l.notificationBarTitle,
            subtitle: subtitle,
            child: Switch(
              key: const ValueKey('message-notifications'),
              value: active ?? false,
              onChanged: active == null || _controller.busy
                  ? null
                  : (value) async {
                      if (value && needsLogin) {
                        await widget.onSignIn();
                        if (mounted) await _refresh();
                        return;
                      }
                      await _controller.setEnabled(value);
                      if (mounted) await _syncPreferences();
                    },
            ),
          ),
          if (_controller.failed || _syncFailed)
            SettingsRow(
              c: widget.c,
              title: l.notificationSettingsFailed,
              subtitle: '',
              child: TextButton(
                onPressed: _controller.busy ? null : _refresh,
                child: Text(l.retryAction),
              ),
            ),
          if (active == false && _controller.selected)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: const ValueKey('cancel-bar-intent'),
                onPressed: _controller.busy
                    ? null
                    : () async {
                        await _controller.setEnabled(false);
                        if (mounted) await _syncPreferences();
                      },
                child: Text(l.notificationBarCancel),
              ),
            ),
          if (_controller.powerHint) Text(l.notificationBarPowerHint),
          if (active == true && _controller.edgeSupported) ...[
            SettingsRow(
              c: widget.c,
              title: l.notificationBarOptionalEdge,
              subtitle: _controller.edgeFailed
                  ? l.notificationSettingsFailed
                  : _controller.edgeNeedsPermission ||
                        (_controller.edgeEnabled && !_controller.edgePermission)
                  ? l.notificationEdgePermission
                  : _controller.edgeEnabled
                  ? _controller.edgeRunning
                        ? l.notificationBarEdgeActive
                        : l.notificationBarRestart
                  : '',
              child: Switch(
                key: const ValueKey('message-edge'),
                value: _controller.edgeEnabled,
                onChanged: _controller.edgeBusy || _controller.busy
                    ? null
                    : _controller.setEdge,
              ),
            ),
            if (_controller.edgeEnabled &&
                !_controller.edgeRunning &&
                !_controller.edgeBusy)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: const ValueKey('message-edge-restart'),
                  onPressed: () => _controller.setEdge(true),
                  child: Text(
                    _controller.edgePermission
                        ? l.retryAction
                        : l.authorizeAction,
                  ),
                ),
              ),
          ],
          if (active == true &&
              _controller.bubbleSupported &&
              !_controller.edgeEnabled) ...[
            SettingsRow(
              c: widget.c,
              title: l.notificationBarOptionalBubble,
              subtitle: '',
              child: Switch(
                key: const ValueKey('message-bubble'),
                value: _controller.bubbleEnabled,
                onChanged: _controller.bubbleBusy
                    ? null
                    : (value) => _controller.setBubble(value, value),
              ),
            ),
            if (_controller.bubbleEnabled) ...[
              TextButton(
                onPressed: _controller.openBubbleSettings,
                child: Text(l.notificationBubbleSystem),
              ),
            ],
            if (_controller.bubbleFailed) Text(l.notificationSettingsFailed),
          ],
        ],
      );
    },
  );
}
