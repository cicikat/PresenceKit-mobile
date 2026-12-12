import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/phone_usage.dart';
import '../services/backend_client.dart';
import '../services/phone_usage_bridge.dart';
import '../services/platform_settings_channel.dart';

enum UsageIssue {
  unsupported,
  upgrade,
  offline,
  pending,
  changed,
  failed,
  unbound,
}

/// Mutations and sampling are serialized. Pause / change of consent invalidate a
/// sample synchronously, including while the HTTP transport awaits its socket.
class PhoneUsageController extends ChangeNotifier {
  PhoneUsageController({
    required BackendClient Function() backend,
    required String? Function() token,
    String? Function()? character,
    String? Function()? owner,
    required bool Function() foreground,
  }) : _backend = backend,
       _token = token,
       _character = character,
       _owner = owner,
       _foreground = foreground;

  final BackendClient Function() _backend;
  final String? Function() _token;
  final String? Function()? _character, _owner;
  final bool Function() _foreground;
  late Future<void> _tail = Future.value();
  int _epoch = 0;
  bool _disposed = false, _sampling = false;
  PhoneUsageBinding? _binding;
  PhoneUsageSettings settings = const PhoneUsageSettings();
  UsageMap device = {}, preview = {}, shared = {};
  UsageIssue? issue;
  bool busy = false, available = false;
  int? receivedAt;
  String? get scope => _binding?.scope;
  bool get granted => device['granted'] == true;
  bool get supported => device['supported'] == true;
  bool get hasConsent => settings.enabled && granted;
  bool get canEdit => !busy && scope != null;
  bool get supportsMonitor => device['continuous_supported'] == true;
  bool get notifications => device['notification_allowed'] == true;
  bool get allEnabled {
    final p = settings.policy;
    return hasConsent &&
        settings.review &&
        settings.statistics &&
        p.read &&
        p.history &&
        p.proactive &&
        !p.muted &&
        p.level != 'totals';
  }

  // A background grant is session-only. It never survives a process or role change.
  PhoneUsageBinding? _monitor;
  bool get monitoring => _monitor != null && identical(_monitor, _binding);
  bool _installed = false;

  Future<void> enableAll(String expected) async {
    if (!canEdit || scope != expected || !granted || !_foreground()) return;
    await change(expected, {
      'enabled': true,
      'review': true,
      'statistics': true,
      'level': settings.policy.level == 'alias' ? 'alias' : 'category',
      'read': true,
      'history': true,
      'proactive': true,
      'muted': false,
    });
    if (scope == expected && allEnabled && supportsMonitor && notifications) {
      await startMonitor(expected);
    }
  }

  Future<void> startMonitor(String expected) async {
    final b = _binding;
    if (b == null ||
        !_belongs(b) ||
        b.scope != expected ||
        !canEdit ||
        !_foreground() ||
        !hasConsent ||
        !settings.review ||
        !supportsMonitor ||
        !notifications ||
        monitoring ||
        issue != null) {
      return;
    }
    final ticket = _epoch;
    busy = true;
    _emit();
    PhoneUsageBinding.channel.setMethodCallHandler(_nativeEvent);
    _installed = true;
    try {
      final answer = await b.native('startMonitoring');
      if (!_live(b, ticket) || answer['started'] != true) {
        await b.native('stopMonitoring');
        return;
      }
      _monitor = b;
    } catch (_) {
      unawaited(_stop(b));
    } finally {
      if (_belongs(b)) {
        busy = false;
        _emit();
      }
    }
  }

  Future<void> _stop(PhoneUsageBinding b) async {
    try {
      await b.native('stopMonitoring');
    } catch (_) {
      // No Dart recipient remains enabled even if the notification is late.
    }
  }

  void stopMonitor() {
    final b = _monitor;
    if (b == null) return;
    _monitor = null;
    _epoch++;
    unawaited(_stop(b));
    pause();
  }

  Future<void> _nativeEvent(MethodCall call) async {
    final b = _monitor;
    if (b == null || b.scope != call.arguments || !_belongs(b)) return;
    if (call.method == 'tick') {
      if (!_foreground()) await refresh(background: true);
    } else if (call.method == 'stopped' || call.method == 'revoked') {
      _monitor = null;
      pause();
      if (call.method == 'revoked') {
        device = {...device, 'granted': false};
        _emit();
        await _queue(() async {
          if (!_belongs(b)) return;
          await b.invalidate();
          final local = await b.native(
            'configure',
            settings.edit({'enabled': false}).native,
          );
          if (!_belongs(b)) return;
          _status(local, b);
          try {
            bool valid() => _belongs(b) && b.pending;
            final old = await b.remote(valid);
            await b.commit(valid, old['revision'], const PhoneUsagePolicy());
          } catch (_) {
            if (_belongs(b)) issue = UsageIssue.pending;
          }
          if (_belongs(b)) _emit();
        });
      }
    }
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _queue(Future<void> Function() run) {
    _tail = _tail.then((_) => run()).catchError((Object _) {
      if (!_disposed) {
        issue = UsageIssue.failed;
        _emit();
      }
    });
    return _tail;
  }

  PhoneUsageBinding? _current() {
    final character = _character?.call()?.trim() ?? '';
    final token = _token()?.trim() ?? '';
    if (!PlatformSettingsChannel.available ||
        token.isEmpty ||
        character.isEmpty) {
      return null;
    }
    final backend = _backend(), owner = _owner?.call()?.trim() ?? '';
    final last = _binding;
    if (last != null &&
        identical(last.backend, backend) &&
        last.character == character &&
        last.token == token &&
        last.owner == owner) {
      return last;
    }
    return PhoneUsageBinding(backend, token, owner, character);
  }

  bool _belongs(PhoneUsageBinding b) => !_disposed && identical(b, _current());
  bool _live(PhoneUsageBinding b, int ticket) =>
      _belongs(b) && _epoch == ticket && _foreground();

  void _reset() {
    _epoch++;
    _binding = null;
    settings = const PhoneUsageSettings();
    device = {};
    preview = {};
    shared = {};
    receivedAt = null;
    available = false;
    busy = false;
    issue = null;
  }

  /// Called also when the profile changes in place without changing the node.
  void checkIdentity() {
    final b = _binding;
    if (b != null && !_belongs(b)) detach();
  }

  void detach() {
    final b = _binding;
    if (_monitor != null) unawaited(_stop(_monitor!));
    _monitor = null;
    _reset();
    _emit();
    if (b == null) return;
    unawaited(
      _queue(() async {
        await b.restore();
        final state = await b.native('status');
        final revoke = b.policy.shares || b.pending;
        if (revoke) await b.invalidate();
        if (state['enabled'] == true) {
          await b.native(
            'configure',
            PhoneUsageSettings.from(
              state,
              b.policy,
            ).edit({'enabled': false}).native,
          );
        }
        if (revoke) {
          // Only the old pinned tuple may receive this denial. Never obtain a new
          // grant on behalf of a different, currently selected user.
          try {
            bool same() => b.scope != _binding?.scope;
            final remote = await b.remote(same);
            await b.commit(same, remote['revision'], const PhoneUsagePolicy());
          } catch (_) {
            /* durable revocation is retried on return */
          }
        }
      }),
    );
  }

  void pause() {
    if (monitoring) return;
    final b = _binding;
    _epoch++;
    preview = {};
    shared = {};
    _emit();
    if (b == null) return;
    unawaited(
      _queue(() async {
        await b.restore();
        bool bound() => _disposed || _belongs(b);
        if (!b.policy.shares || b.pending || !bound()) return;
        try {
          await b.post(bound, {'paused': true});
        } catch (_) {
          /* the durable pause is retried before the next sample */
        }
      }),
    );
  }

  void _report(Object error, PhoneUsageBinding b) {
    issue = error is MissingPluginException
        ? UsageIssue.unsupported
        : error is BackendException && [404, 405].contains(error.statusCode)
        ? UsageIssue.upgrade
        : b.pending
        ? UsageIssue.pending
        : error is BackendException && error.statusCode == 409
        ? UsageIssue.changed
        : UsageIssue.offline;
    available = false;
    shared = {};
  }

  Future<void> _failure(Object error, PhoneUsageBinding b) async {
    if (b.policy.shares &&
        (error is FormatException ||
            error is BackendException &&
                const [
                  401,
                  403,
                  404,
                  405,
                  409,
                  410,
                ].contains(error.statusCode))) {
      await b.invalidate();
      if (!_belongs(b)) return;
      _status(device, b);
    }
    if (_belongs(b)) _report(error, b);
  }

  void _status(UsageMap data, PhoneUsageBinding b) {
    device = {
      for (final key in ['continuous_supported', 'notification_allowed'])
        if (device.containsKey(key)) key: device[key],
      ...data,
    };
    settings = PhoneUsageSettings.from(data, b.policy);
  }

  void _server(UsageMap data) {
    available = true;
    receivedAt = data['received_at'] is int ? data['received_at'] : null;
  }

  Future<void> refresh({bool inspect = false, bool background = false}) {
    final inSession = background && monitoring;
    if (_disposed ||
        (!_foreground() && !inSession) ||
        (!inspect && _sampling)) {
      return Future.value();
    }
    checkIdentity();
    final b = _current();
    if (b == null) {
      issue = PlatformSettingsChannel.available
          ? UsageIssue.unbound
          : UsageIssue.unsupported;
      _emit();
      return Future.value();
    }
    _binding = b;
    final ticket = _epoch;
    bool live() =>
        _belongs(b) &&
        ticket == _epoch &&
        (inSession ? identical(_monitor, b) && !_foreground() : _foreground());
    _sampling = true;
    return _queue(() async {
      try {
        if (!live()) return;
        await b.restore();
        if (!live()) return;
        final local = await b.native('status');
        if (!live()) return;
        if (monitoring && local['continuous_running'] != true) {
          stopMonitor();
          if (_foreground()) unawaited(refresh(inspect: true));
          return;
        }
        _status(local, b);
        issue = null;
        if (!supported) issue = UsageIssue.unsupported;
        if ((!hasConsent || !supported) &&
            (b.policy.shares || settings.enabled)) {
          final before = settings;
          if (b.policy.shares) await b.invalidate();
          if (before.enabled && live()) {
            final off = await b.native(
              'configure',
              before.edit({'enabled': false}).native,
            );
            if (!live()) return;
            _status(off, b);
          }
        }
        if (!live()) return;
        if (inspect && !b.pending && !b.policy.shares) {
          // Local-only recording and review must not depend on a reachable node.
          try {
            final remote = await b.remote(live);
            _server(remote);
            b.revision = remote['revision'];
          } catch (error) {
            if (!live()) return;
            _report(error, b);
          }
        } else if (b.pending || (b.policy.shares && (inspect || !available))) {
          final remote = await b.remote(live);
          if (b.pending) {
            final cleared = await b.commit(
              live,
              remote['revision'],
              const PhoneUsagePolicy(),
            );
            if (!live()) return;
            _server(cleared);
            _status(device, b);
            preview = {};
            shared = {};
            return;
          }
          if (b.policy.shares && !b.agrees(remote)) {
            b.policy = const PhoneUsagePolicy();
            await b.persist();
            if (!live()) return;
            _status(device, b);
            shared = {};
            issue = UsageIssue.changed;
          }
          _server(remote);
          b.revision = remote['revision'];
        }
        if (!hasConsent || !supported || !live()) return;
        if (b.paused && b.policy.shares) await b.post(live, {'paused': true});
        if (!live() ||
            (!b.policy.transmitting &&
                !settings.statistics &&
                !inspect &&
                !inSession)) {
          return;
        }
        final sample = await b.native('sample', {
          'recent': b.policy.transmitting || inspect,
          'history': settings.statistics,
        });
        if (!live()) return;
        if (inSession && sample['continuous_running'] != true) {
          stopMonitor();
          return;
        }
        if (sample['granted'] != true || sample['enabled'] != true) {
          preview = {};
          shared = {};
          device = sample;
          if (b.policy.shares) {
            await b.invalidate();
            if (live()) unawaited(refresh(inspect: true));
          }
          return;
        }
        final summary = sample['summary'] as Map? ?? {};
        device = {...device, 'last_sample_at': sample['last_sample_at']};
        preview = projectPhoneUsage(summary, settings, local: true);
        final payload = projectPhoneUsage(summary, settings);
        if (!b.policy.transmitting ||
            !live() ||
            b.pending ||
            !payload.containsKey('recent')) {
          shared = {};
          return;
        }
        final sent = await b.post(live, payload);
        if (!live()) return;
        _server(sent);
        shared = payload;
      } catch (e) {
        if (live()) await _failure(e, b);
      } finally {
        _sampling = false;
        if (live()) _emit();
      }
    });
  }

  Future<void> change(String? expected, UsageMap patch, {bool clear = false}) {
    final b = _binding;
    if (b == null ||
        !_belongs(b) ||
        expected != b.scope ||
        busy ||
        !_foreground()) {
      return Future.value();
    }
    final desired = clear ? const PhoneUsageSettings() : settings.edit(patch);
    if (desired.enabled && (!granted || !supported)) return Future.value();
    if (monitoring && (!desired.enabled || !desired.review)) {
      _monitor = null;
      unawaited(_stop(b));
    }
    final ticket = ++_epoch;
    bool live() => _live(b, ticket);
    busy = true;
    issue = null;
    preview = {};
    shared = {};
    receivedAt = null;
    _emit();
    return _queue(() async {
      try {
        await b.restore();
        if (!_belongs(b)) return;
        final revoke = b.policy.shares || b.pending || clear;
        final remote = revoke || desired.policy.shares;
        final previous = b.revision;
        // Arm the durable barrier before making any change that might leave the
        // server with wider consent than this phone. A failed grant never retries.
        if (remote) await b.invalidate();
        if (!_belongs(b)) return;
        final local = clear
            ? await b.native('clear')
            : await b.native('configure', desired.native);
        if (!_belongs(b)) return;
        _status(local, b);
        if (!live() || (desired.enabled && !hasConsent)) return;
        if (remote) {
          final snap = await b.remote(live);
          final int revision = snap['revision'];
          if (desired.policy.shares && previous != revision) {
            issue = UsageIssue.changed;
            await b.commit(live, revision, const PhoneUsagePolicy());
          } else {
            final reply = await b.commit(live, revision, desired.policy);
            if (live()) _server(reply);
          }
        } else {
          b.policy = desired.policy;
          await b.persist();
        }
        if (!live()) return;
        _status(local, b);
        if (settings.enabled && issue == null) {
          unawaited(refresh(inspect: true));
        }
      } catch (e) {
        if (_belongs(b)) await _failure(e, b);
      } finally {
        if (_belongs(b)) {
          busy = false;
          _emit();
        }
      }
    });
  }

  Future<List<UsageMap>> apps(String expected) async {
    final b = _binding;
    if (b == null || b.scope != expected || !hasConsent || !_belongs(b)) {
      return [];
    }
    final ticket = _epoch;
    final apps = (await b.native('apps'))['apps'];
    if (!_live(b, ticket) || apps is! List) return [];
    return apps.whereType<Map>().map((e) => UsageMap.from(e)).toList();
  }

  Future<void> openSettings() async {
    final b = _binding;
    if (b == null || !_belongs(b)) return;
    try {
      await b.native('openSettings');
    } catch (_) {
      if (_belongs(b)) {
        issue = UsageIssue.failed;
        _emit();
      }
    }
  }

  @override
  void dispose() {
    if (_installed) PhoneUsageBinding.channel.setMethodCallHandler(null);
    if (_monitor != null) unawaited(_stop(_monitor!));
    _monitor = null;
    pause();
    _disposed = true;
    _epoch++;
    super.dispose();
  }
}
