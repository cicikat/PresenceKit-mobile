/// Local preferences never imply a server-side grant.
typedef UsageMap = Map<String, dynamic>;

class PhoneUsagePolicy {
  const PhoneUsagePolicy({
    this.read = false,
    this.proactive = false,
    this.history = false,
    this.level = 'totals',
    this.muted = false,
  });
  final bool read, proactive, history, muted;
  final String level;
  bool get shares => read || proactive;
  bool get transmitting => read || (proactive && !muted);
  factory PhoneUsagePolicy.from(Map data) {
    final read = data['read'] == true;
    return PhoneUsagePolicy(
      read: read,
      proactive: data['proactive'] == true,
      history: read && data['history'] == true,
      muted: data['muted'] == true,
      level: const ['category', 'alias'].contains(data['level'])
          ? data['level']
          : 'totals',
    );
  }
  UsageMap get json => {
    'read': read,
    'proactive': proactive,
    'history': history,
    'level': level,
    'muted': muted,
  };
  bool matches(Map other) => json.entries.every((e) => other[e.key] == e.value);
}

class PhoneUsageSettings {
  const PhoneUsageSettings({
    this.enabled = false,
    this.review = false,
    this.statistics = false,
    this.aliases = const {},
    this.policy = const PhoneUsagePolicy(),
  });
  final bool enabled, review, statistics;
  final Map<String, String> aliases;
  final PhoneUsagePolicy policy;
  factory PhoneUsageSettings.from(Map local, PhoneUsagePolicy policy) =>
      PhoneUsageSettings(
        enabled: local['enabled'] == true,
        review: local['review'] == true,
        statistics: local['statistics'] == true,
        aliases: Map<String, String>.from(local['aliases'] as Map? ?? {}),
        policy: policy,
      );
  PhoneUsageSettings edit(UsageMap changes) {
    final on = changes['enabled'] as bool? ?? enabled;
    final stats = changes['statistics'] as bool? ?? statistics;
    final p = PhoneUsagePolicy.from({
      ...policy.json,
      ...changes,
      if (!stats) 'history': false,
    });
    return PhoneUsageSettings(
      enabled: on,
      statistics: stats,
      review: changes['review'] as bool? ?? review,
      aliases: Map<String, String>.from(changes['aliases'] as Map? ?? aliases),
      policy: on ? p : const PhoneUsagePolicy(),
    );
  }

  UsageMap get native => {
    'enabled': enabled,
    'statistics': statistics,
    'review': review,
    'detail': policy.level == 'totals' ? 'total' : policy.level,
    'aliases': aliases,
  };
}

/// Even a newer native implementation may only send these fields. In
/// particular, application labels, package names and raw events stay local.
UsageMap projectPhoneUsage(
  Map summary,
  PhoneUsageSettings settings, {
  bool local = false,
}) {
  final p = settings.policy;
  final categories = p.level != 'totals';
  final names = (local || p.read) && p.level == 'alias';
  final aliases = settings.aliases.values.toSet();
  const allowed = {
    'games',
    'media',
    'social',
    'reading',
    'work',
    'other',
    'unknown',
  };
  UsageMap info(Map src, {String prefix = ''}) {
    final category = src['${prefix}category'];
    final alias = src['${prefix}alias'];
    return {
      if (categories && allowed.contains(category))
        '${prefix}category': category,
      if (names && alias is String && aliases.contains(alias))
        '${prefix}alias': alias,
    };
  }

  UsageMap numbers(Map src, List<String> keys) => {
    for (final key in keys)
      if (src[key] is int) key: src[key],
  };
  final result = <String, dynamic>{};
  final r = summary['recent'];
  if (r is Map &&
      (local || p.transmitting) &&
      r['observed_at'] is int &&
      const {
        'available',
        'screen_off',
        'paused',
        'unavailable',
        'unknown',
      }.contains(r['status'])) {
    result['recent'] = {
      'observed_at': r['observed_at'],
      'status': r['status'],
      if (r['status'] == 'available') ...{
        ...info(r),
        ...info(r, prefix: 'previous_'),
        ...numbers(r, [
          'continuous_seconds',
          'switches_5m',
          'interactive_seconds',
        ]),
        if (const {
          'opened',
          'switched',
          'continued',
          'background',
          'screen_off',
          'unknown',
        }.contains(r['transition']))
          'transition': r['transition'],
      },
    };
  }
  if (settings.statistics && (local || p.history)) {
    for (final period in ['week', 'month']) {
      final s = summary[period];
      if (s is! Map ||
          s['timezone'] is! String ||
          s['mixed_timezone'] is! bool) {
        continue;
      }
      result[period] = {
        ...numbers(s, [
          'observed_at',
          'start_at',
          'covered_days',
          'period_days',
          'interactive_seconds',
          'sessions',
        ]),
        'timezone': s['timezone'],
        'mixed_timezone': s['mixed_timezone'],
        'top': [
          if (categories)
            for (final entry in (s['top'] as List? ?? []).whereType<Map>().take(
              5,
            ))
              if (allowed.contains(entry['category']) &&
                  entry['seconds'] is int)
                {...info(entry), 'seconds': entry['seconds']},
        ],
      };
    }
  }
  return result;
}
