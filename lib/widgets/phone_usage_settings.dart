import 'dart:async';
import 'package:flutter/material.dart';
import '../controllers/phone_usage_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import '../models/phone_usage.dart';
import '../services/platform_settings_channel.dart';
import 'common_widgets.dart';
import 'capability_widgets.dart';
import 'settings_editor_widgets.dart';

class PhoneUsageSettingsPanel extends StatefulWidget {
  const PhoneUsageSettingsPanel({
    super.key,
    required this.c,
    required this.controller,
    required this.character,
    required this.readOnly,
    required this.legacy,
    required this.onLegacy,
  });
  final YxPalette c;
  final PhoneUsageController controller;
  final String Function()? character;
  final bool readOnly, legacy;
  final ValueChanged<bool>? onLegacy;
  @override
  State<PhoneUsageSettingsPanel> createState() => _UsagePanel();
}

class _UsagePanel extends State<PhoneUsageSettingsPanel>
    with WidgetsBindingObserver {
  PhoneUsageController get ctl => widget.controller;
  YxPalette get c => widget.c;
  bool _expanded = false;
  bool _custom = false;
  String? _pending;
  bool _waitingForNotice = false;
  DateTime? _until;
  String? _opened;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inspect();
    });
  }

  void _inspect() => unawaited(ctl.refresh(inspect: true));
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_resume());
      });
    }
  }

  Future<void> _resume() async {
    final expected = _pending;
    final notice = _waitingForNotice;
    _waitingForNotice = false;
    _pending = null;
    await ctl.refresh(inspect: true);
    if (!mounted ||
        expected == null ||
        expected != ctl.scope ||
        !_expanded ||
        widget.readOnly ||
        !DateTime.now().isBefore(_until!)) {
      return;
    }
    if (notice) {
      if (ctl.granted && ctl.notifications) await ctl.startMonitor(expected);
      return;
    }
    if (ctl.granted) await _enable(expected);
  }

  Future<void> _enable(String expected) async {
    if (ctl.scope != expected || !ctl.canEdit) return;
    if (!ctl.granted) {
      _pending = expected;
      _until = DateTime.now().add(const Duration(minutes: 2));
      await ctl.openSettings();
      return;
    }
    await ctl.enableAll(expected);
    if (mounted &&
        expected == ctl.scope &&
        ctl.allEnabled &&
        !ctl.notifications &&
        ctl.supportsMonitor) {
      await _requestNotice(expected);
    }
  }

  Future<void> _requestNotice(String expected) async {
    _pending = expected;
    _waitingForNotice = true;
    _until = DateTime.now().add(const Duration(minutes: 2));
    try {
      await PlatformSettingsChannel.channel.invokeMethod<void>(
        'requestNotificationPermission',
      );
    } catch (_) {
      _pending = null;
      _waitingForNotice = false;
      return;
    }
    if (!mounted || expected != ctl.scope) return;
    await ctl.refresh(inspect: true);
    if (mounted && ctl.notifications && expected == ctl.scope) {
      _pending = null;
      _waitingForNotice = false;
      await ctl.startMonitor(expected);
    }
  }

  Future<void> _toggleAll(String expected, bool on) async {
    _pending = null;
    _waitingForNotice = false;
    if (!on) {
      await ctl.change(expected, {'enabled': false});
      return;
    }
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l.usageAllTitle),
        content: Text(l.usageAllBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.usageAllConfirm),
          ),
        ],
      ),
    );
    if (mounted && expected == ctl.scope && ok == true && !widget.readOnly) {
      await _enable(expected);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _headline(AppLocalizations l) {
    final issue = switch (ctl.issue) {
      UsageIssue.upgrade => l.usageUpgrade,
      UsageIssue.offline => l.usageOffline,
      UsageIssue.pending => l.usagePending,
      UsageIssue.unbound => l.usageUnbound,
      UsageIssue.unsupported => l.ambientUnsupported,
      UsageIssue.changed => l.usageChanged,
      UsageIssue.failed => l.ambientSettingFailed,
      null => null,
    };
    if (issue != null) return issue;
    if (ctl.device.isEmpty) return l.capabilityLoading;
    if (!ctl.granted) return l.ambientUsagePermissionMissing;
    if (!ctl.settings.enabled) return l.disabledStatus;
    if (ctl.monitoring) return l.usageMonitorOn;
    if (ctl.settings.review) return l.usageMonitorOff;
    final last = ctl.receivedAt;
    if (last != null && ctl.settings.policy.shares) {
      return l.usageUpdated(_time(last));
    }
    final local = ctl.device['last_sample_at'];
    if (!ctl.settings.policy.shares && local is int && local > 0) {
      return '${l.usageOfflineLocal} · ${l.usageWhen(_time(local))}';
    }
    return ctl.settings.policy.shares ? l.usageForeground : l.usageOfflineLocal;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ctl,
    builder: (context, _) {
      final l = context.l10n;
      final scope = ctl.scope;
      final open = _expanded && scope == _opened && !widget.readOnly;
      final s = ctl.settings, p = s.policy;
      final role = widget.character?.call().trim() ?? '';
      final editable = ctl.canEdit;
      Widget toggle(String key, String title, bool value, [String sub = '']) =>
          SettingsRow(
            c: c,
            title: title,
            subtitle: sub,
            child: Switch(
              key: ValueKey('usage-$key'),
              value: value,
              onChanged: editable ? (v) => ctl.change(scope, {key: v}) : null,
            ),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CapabilityRow(
            c: c,
            icon: Icons.phone_android_rounded,
            title: l.usageTitle,
            subtitle: _headline(l),
            enabled: ctl.hasConsent,
            actionLabel: '',
            trailing: widget.readOnly
                ? const SizedBox.shrink()
                : YxIconButton(
                    c: c,
                    icon: open ? Icons.expand_less : Icons.expand_more,
                    tooltip: l.usageTitle,
                    onPressed: () {
                      setState(() {
                        _expanded = !open;
                        _pending = null;
                        _waitingForNotice = false;
                        _custom = false;
                        _opened = ctl.scope;
                      });
                      if (!open) _inspect();
                    },
                  ),
          ),
          if (widget.readOnly)
            CapabilityRow(
              c: c,
              icon: Icons.light_mode_outlined,
              title: l.ambientUsageTitle,
              subtitle: widget.legacy ? l.enabledStatus : l.disabledStatus,
              enabled: widget.legacy,
              actionLabel: '',
              trailing: const SizedBox.shrink(),
            ),
          if (open) ...[
            if (ctl.issue != null)
              TextButton(
                onPressed: ctl.busy ? null : _inspect,
                child: Text(l.retryAction),
              ),
            if (ctl.supported) ...[
              SettingsRow(
                c: c,
                title: l.usageAll,
                subtitle: role.isEmpty ? l.usageTitle : l.usageRole(role),
                child: Switch(
                  key: const ValueKey('usage-all'),
                  value: ctl.allEnabled,
                  onChanged: editable && scope != null
                      ? (v) => _toggleAll(scope, v)
                      : null,
                ),
              ),
              if (!ctl.granted)
                TextButton(
                  onPressed: ctl.openSettings,
                  child: Text(l.ambientOpenUsageAccess),
                )
              else ...[
                if (s.enabled &&
                    s.review &&
                    ctl.supportsMonitor &&
                    scope != null)
                  SettingsRow(
                    c: c,
                    title: l.usageSession,
                    subtitle: ctl.notifications
                        ? l.usageSessionHint
                        : l.usageNeedsNotice,
                    child: Switch(
                      key: const ValueKey('usage-session'),
                      value: ctl.monitoring,
                      onChanged: !editable
                          ? null
                          : (v) {
                              if (!v) {
                                ctl.stopMonitor();
                              } else if (!ctl.notifications) {
                                unawaited(_requestNotice(scope));
                              } else {
                                unawaited(ctl.startMonitor(scope));
                              }
                            },
                    ),
                  ),
                TextButton(
                  key: const ValueKey('usage-custom'),
                  onPressed: () => setState(() => _custom = !_custom),
                  child: Text(l.usageCustom),
                ),
                if (_custom) ...[
                  toggle(
                    'enabled',
                    l.usageLocal,
                    s.enabled,
                    s.review ? '' : l.usageForeground,
                  ),
                  if (s.enabled) ...[
                    toggle(
                      'review',
                      l.usageReview,
                      s.review,
                      l.usageReviewHint,
                    ),
                    toggle(
                      'statistics',
                      l.usageStats,
                      s.statistics,
                      l.usageStatsHint,
                    ),
                    if (ctl.available || p.shares) ...[
                      toggle('read', l.usageRead, p.read, l.usageReadHint),
                      if (p.read && s.statistics)
                        toggle('history', l.usageHistory, p.history),
                      toggle(
                        'proactive',
                        l.usageProactive,
                        p.proactive,
                        l.usageProactiveHint,
                      ),
                      if (p.proactive) toggle('muted', l.usageMute, p.muted),
                    ],
                    SettingsRow(
                      c: c,
                      title: l.usageDetail,
                      subtitle: p.level == 'alias'
                          ? l.usageAliasWarning
                          : !p.shares
                          ? l.usageLocalOnlyHint
                          : '',
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final v in [
                            ('totals', l.usageTotals),
                            ('category', l.usageCategory),
                            ('alias', l.usageAlias),
                          ])
                            ChoiceChip(
                              label: Text(v.$2),
                              selected: p.level == v.$1,
                              onSelected: editable
                                  ? (selected) {
                                      if (selected) {
                                        ctl.change(scope, {'level': v.$1});
                                      }
                                    }
                                  : null,
                            ),
                        ],
                      ),
                    ),
                    if (p.level == 'alias' && scope != null)
                      TextButton(
                        onPressed: editable ? () => _pick(scope) : null,
                        child: Text(l.usageChoose),
                      ),
                  ],
                ],
                if (s.enabled) ...[
                  _heading(l.usageOnlyLocal),
                  ..._readings(l, ctl.preview),
                  if (p.shares) ...[
                    _heading(l.usageShared),
                    ..._readings(l, ctl.shared),
                  ],
                ],
              ],
              TextButton(
                onPressed: editable ? () => _clear(scope) : null,
                style: TextButton.styleFrom(foregroundColor: c.danger),
                child: Text(l.usageClear),
              ),
            ],
            SettingsRow(
              c: c,
              title: l.ambientUsageTitle,
              subtitle: l.ambientUsageDescription,
              child: Switch(value: widget.legacy, onChanged: widget.onLegacy),
            ),
          ],
        ],
      );
    },
  );

  String _time(int time) {
    final date = DateTime.fromMillisecondsSinceEpoch(time * 1000);
    return '${MaterialLocalizations.of(context).formatShortDate(date)} ${TimeOfDay.fromDateTime(date).format(context)}';
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: serif(c, 16, weight: FontWeight.w600)),
  );
  Iterable<Widget> _readings(AppLocalizations l, UsageMap values) sync* {
    String duration(int n) => l.usageLength(n ~/ 60, n % 60);
    String name(Map item, [String prefix = '']) =>
        item['${prefix}alias'] as String? ??
        switch (item['${prefix}category']) {
          'games' => l.usageGames,
          'media' => l.usageMedia,
          'social' => l.usageSocial,
          'reading' => l.usageReading,
          'work' => l.usageWork,
          'other' => l.usageOther,
          'unknown' => l.usageUnknown,
          _ => '',
        };
    Widget row(String title, String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text('$title · $text', style: mono(c, 12, color: c.ink2)),
    );
    if (values.isEmpty) {
      yield row(l.usageRecently, l.usageEmpty);
      return;
    }
    for (final period in [
      ('recent', l.usageRecently),
      ('week', l.usageWeek),
      ('month', l.usageMonth),
    ]) {
      final data = values[period.$1];
      if (data is! Map) continue;
      final lines = [
        if (data['observed_at'] is int) l.usageWhen(_time(data['observed_at'])),
        if (data['status'] != null && data['status'] != 'available')
          l.usagePaused,
        if (name(data, 'previous_').isNotEmpty)
          '${l.usageOld}: ${name(data, 'previous_')}',
        if (name(data).isNotEmpty)
          [
            switch (data['transition']) {
              'opened' => l.usageTransitionOpen,
              'switched' => l.usageTransitionSwitch,
              'continued' => l.usageTransitionContinue,
              'background' => l.usageTransitionClose,
              _ => '',
            },
            name(data),
          ].where((s) => s.isNotEmpty).join(' '),
        if (data['continuous_seconds'] is int)
          '${l.usageContinuous}: ${duration(data['continuous_seconds'])}',
        if (data['covered_days'] is int && data['period_days'] is int)
          l.usageCoverage(data['covered_days'], data['period_days']),
        if (data['mixed_timezone'] == true) l.usageMixed,
        if (data['interactive_seconds'] is int)
          '${l.usageScreen}: ${duration(data['interactive_seconds'])}',
        if (data['sessions'] is int) l.usageCount(data['sessions']),
        for (final entry in (data['top'] as List? ?? []).whereType<Map>())
          '${name(entry)}: ${duration(entry['seconds'])}',
      ];
      yield row(period.$2, lines.join(' · '));
    }
  }

  Future<void> _clear(String? scope) async {
    final l = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.usageClear),
        content: Text(l.usageClearHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancelAction),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.usageClear),
          ),
        ],
      ),
    );
    if (mounted && yes == true) await ctl.change(scope, {}, clear: true);
  }

  Future<void> _pick(String scope) async {
    final l = context.l10n;
    List<UsageMap> apps;
    try {
      apps = await ctl.apps(scope);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.ambientReadFailed)));
      }
      return;
    }
    if (!mounted || ctl.scope != scope) return;
    final selected = await showDialog<UsageMap>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l.usageChoose),
        children: [
          if (apps.isEmpty)
            SimpleDialogOption(
              child: Text(l.usageNoApps),
              onPressed: () => Navigator.pop(context),
            ),
          for (final app in apps)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, app),
              child: Text(
                [
                  app['label'],
                  ctl.settings.aliases[app['id']],
                ].whereType<String>().join(' · '),
              ),
            ),
        ],
      ),
    );
    if (!mounted || ctl.scope != scope || selected == null) return;
    final id = selected['id'] as String;
    final form = GlobalKey<FormState>();
    String value = ctl.settings.aliases[id] ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(selected['label'] as String),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: 24,
            decoration: InputDecoration(helperText: l.usageAliasHint),
            onChanged: (s) => value = s.trim(),
            validator: (_) =>
                value.isEmpty ||
                    RegExp(r'^[a-zA-Z0-9一-龥 _-]{1,24}$').hasMatch(value)
                ? null
                : l.usageAliasBad,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.cancelAction),
          ),
          TextButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: Text(l.saveAction),
          ),
        ],
      ),
    );
    if (!mounted || ctl.scope != scope || ok != true) return;
    final aliases = {...ctl.settings.aliases};
    if (value.isEmpty) {
      aliases.remove(id);
    } else {
      aliases[id] = value;
    }
    await ctl.change(scope, {'aliases': aliases});
  }
}
