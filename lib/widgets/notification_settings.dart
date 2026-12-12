import 'package:flutter/material.dart';

import '../controllers/notification_settings_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'fcm_push_settings.dart';
import 'settings_editor_widgets.dart';
import 'settings_module.dart';

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({
    super.key,
    required this.c,
    required this.hasCredential,
    required this.characterId,
    required this.onEditRelay,
    required this.onChanged,
  });

  final YxPalette c;
  final bool hasCredential;
  final String? characterId;
  final Future<void> Function() onEditRelay;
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
    _controller.refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    await _controller.refresh();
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
      final selected = _controller.enabled;
      final subtitle = selected == null
          ? l.notificationSettingsUnknown
          : !selected
          ? l.notificationSettingsOff
          : !widget.hasCredential
          ? l.notificationSettingsCredential
          : !_controller.permission
          ? l.notificationSettingsPermission
          : _controller.fcm
          ? l.notificationSettingsSystem
          : l.notificationSettingsCompatibility;
      return SettingsModule(
        c: widget.c,
        title: l.notificationSettingsTitle,
        icon: Icons.notifications_none_rounded,
        children: [
          SettingsRow(
            c: widget.c,
            title: l.notificationSettingsTitle,
            subtitle: subtitle,
            child: Switch(
              key: const ValueKey('message-notifications'),
              value: selected ?? false,
              onChanged: selected == null || _controller.busy
                  ? null
                  : (value) async {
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
          if (selected == true && !_controller.permission)
            TextButton(
              onPressed: _controller.busy
                  ? null
                  : _controller.requestPermission,
              child: Text(l.authorizeAction),
            ),
          if (_controller.edgeSupported &&
              (selected == true || _controller.edgeEnabled)) ...[
            SettingsRow(
              c: widget.c,
              title: l.notificationEdgeTitle,
              subtitle: _controller.edgeFailed
                  ? l.notificationSettingsFailed
                  : _controller.edgeNeedsPermission ||
                        (_controller.edgeEnabled && !_controller.edgePermission)
                  ? l.notificationEdgePermission
                  : _controller.edgeEnabled
                  ? _controller.edgeRunning
                        ? l.notificationEdgeRunning
                        : l.notificationEdgeStopped
                  : l.notificationEdgeOff,
              child: Switch(
                key: const ValueKey('message-edge'),
                value: _controller.edgeEnabled,
                onChanged:
                    _controller.edgeBusy ||
                        _controller.busy ||
                        (!_controller.edgeEnabled &&
                            (!widget.hasCredential || !_controller.permission))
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
            if (_controller.edgeHuawei && _controller.edgeEnabled)
              ExpansionTile(
                title: Text(l.notificationEdgeHuaweiTitle),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                children: [Text(l.notificationEdgeHuaweiSteps)],
              ),
          ],
          if (_controller.bubbleSupported && !_controller.edgeEnabled) ...[
            SettingsRow(
              c: widget.c,
              title: l.notificationBubbleTitle,
              subtitle: l.notificationBubbleHint,
              child: Switch(
                key: const ValueKey('message-bubble'),
                value: _controller.bubbleEnabled,
                onChanged: _controller.bubbleBusy
                    ? null
                    : (value) =>
                          _controller.setBubble(value, _controller.bubbleQuiet),
              ),
            ),
            if (_controller.bubbleEnabled) ...[
              SettingsRow(
                c: widget.c,
                title: l.notificationBubbleQuiet,
                subtitle: '',
                child: Switch(
                  key: const ValueKey('message-bubble-quiet'),
                  value: _controller.bubbleQuiet,
                  onChanged: _controller.bubbleBusy
                      ? null
                      : (value) => _controller.setBubble(true, value),
                ),
              ),
              TextButton(
                onPressed: _controller.openBubbleSettings,
                child: Text(l.notificationBubbleSystem),
              ),
            ],
            if (_controller.bubbleFailed) Text(l.notificationSettingsFailed),
          ],
          ExpansionTile(
            title: Text(l.notificationSettingsAdvanced),
            children: [
              FcmPushSettings(
                key: ValueKey(_controller.compatibility),
                c: widget.c,
                character: () => widget.characterId,
                onChanged: (_) => _refresh(),
              ),
              SettingsRow(
                c: widget.c,
                title: l.settingsRelayTitle,
                subtitle: l.notificationSettingsRelay,
                child: IconButton(
                  icon: const Icon(Icons.cell_tower_outlined),
                  tooltip: l.settingsEditRelayTooltip,
                  onPressed: () async {
                    await widget.onEditRelay();
                    if (mounted) await _refresh();
                  },
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
