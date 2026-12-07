import 'calendar_summary_widgets.dart';
import 'package:flutter/material.dart';
import '../controllers/conversation_calendar_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';

import 'common_widgets.dart';
import 'life_section_shell.dart';
import 'conversation_presentation.dart';
import '../models/ui_layout.dart';
import 'letter_usage_summary.dart';
import 'reference_typography.dart';

const calendarColors = <String, Color>{
  'jade': Color(0xFF368568),
  'blue': Color(0xFF477EBA),
  'rose': Color(0xFFB56082),
  'amber': Color(0xFFB78135),
};

class CalendarPaletteSetting extends StatelessWidget {
  const CalendarPaletteSetting({
    super.key,
    required this.c,
    required this.value,
    required this.onChanged,
  });
  final YxPalette c;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = [
      l.calendarJade,
      l.calendarBlue,
      l.calendarRose,
      l.calendarAmber,
    ];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.calendarPalette, style: serif(c, 16)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in calendarColors.entries.indexed)
                ChoiceChip(
                  label: Text(labels[entry.$1]),
                  avatar: CircleAvatar(
                    backgroundColor: entry.$2.value,
                    radius: 7,
                  ),
                  selected: value == entry.$2.key,
                  onSelected: (_) => onChanged(entry.$2.key),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ConversationCalendarPage extends StatefulWidget {
  const ConversationCalendarPage({
    super.key,
    required this.c,
    required this.palette,
    required this.name,
    this.characterId,
    this.sessionId,
    required this.createController,
    required this.token,
    required this.onBack,
  });
  final YxPalette c;
  final String palette, name, token;
  final String? characterId;
  final String? sessionId;
  final ConversationCalendarController Function() createController;
  final VoidCallback onBack;
  @override
  State<ConversationCalendarPage> createState() =>
      _ConversationCalendarPageState();
}

class _ConversationCalendarPageState extends State<ConversationCalendarPage> {
  late final controller = widget.createController();
  @override
  void initState() {
    super.initState();
    controller.load();
  }

  @override
  void didUpdateWidget(covariant ConversationCalendarPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.createController != widget.createController ||
        oldWidget.token != widget.token ||
        oldWidget.name != widget.name ||
        oldWidget.characterId != widget.characterId ||
        oldWidget.sessionId != widget.sessionId) {
      controller.load();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final paper =
        ConversationPresentation.dailyOf(context) == DailyLayout.letter;
    final accent = paper
        ? c.character
        : calendarColors[widget.palette] ?? calendarColors['jade']!;
    final dark = c.surface.computeLuminance() < .4;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: dark ? Brightness.dark : Brightness.light,
      surface: c.surface,
      onSurface: c.ink1,
    );
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        fontFamily: paper ? referenceSerifFamily : null,
        segmentedButtonTheme: paper
            ? SegmentedButtonThemeData(
                style: ButtonStyle(
                  shape: WidgetStateProperty.all(
                    const RoundedRectangleBorder(),
                  ),
                ),
              )
            : null,
      ),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final l = context.l10n;
          final data = controller.calendar;
          final labels = [
            l.calendarDay,
            l.calendarWeek,
            l.calendarMonth,
            l.calendarYear,
          ];
          return Column(
            children: [
              if (!paper && !LifeSectionShell.isEmbedded(context))
                PageHeader(
                  c: c,
                  title: l.calendarTitle,
                  trailing: '',
                  eyebrow: widget.name,
                  onBack: widget.onBack,
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => controller.load(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (paper)
                        LetterUsageSummary(
                          c: c,
                          name: widget.name,
                          streak: controller.streak,
                          lowerBound: controller.streakLowerBound,
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color.alphaBlend(
                                  accent.withValues(alpha: dark ? .3 : .15),
                                  c.surface,
                                ),
                                c.surfaceSoft,
                              ],
                            ),
                            border: Border.all(
                              color: accent.withValues(alpha: .25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.auto_awesome_outlined,
                                color: scheme.primary,
                                size: 25,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                controller.streak == null
                                    ? l.calendarTogether(widget.name)
                                    : l.calendarStreak(
                                        widget.name,
                                        '${controller.streakLowerBound ? '≥ ' : ''}${controller.streak}',
                                      ),
                                style: serif(c, 24, weight: FontWeight.w500),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l.calendarStreakHelp,
                                style: TextStyle(color: c.ink2, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 22),
                      SegmentedButton<String>(
                        segments: [
                          for (final entry in [
                            'day',
                            'week',
                            'month',
                            'year',
                          ].indexed)
                            ButtonSegment(
                              value: entry.$2,
                              label: Text(labels[entry.$1]),
                            ),
                        ],
                        selected: {controller.period},
                        onSelectionChanged: (values) =>
                            controller.load(period: values.first),
                        showSelectedIcon: false,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          IconButton(
                            onPressed: controller.loading
                                ? null
                                : () => controller.move(-1),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Expanded(
                            child: Text(
                              data == null
                                  ? l.calendarTitle
                                  : '${data.start} — ${data.end}',
                              textAlign: TextAlign.center,
                              style: mono(c, 12),
                            ),
                          ),
                          IconButton(
                            onPressed: controller.loading
                                ? null
                                : () => controller.move(1),
                            icon: const Icon(Icons.chevron_right),
                          ),
                          IconButton(
                            tooltip: l.refreshAction,
                            onPressed: controller.loading
                                ? null
                                : () => controller.load(),
                            icon: const Icon(Icons.refresh_rounded),
                          ),
                        ],
                      ),
                      if (controller.loading && data == null)
                        const Padding(
                          padding: EdgeInsets.all(36),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (controller.loading)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: LinearProgressIndicator(),
                        ),
                      if (controller.error != null) ...[
                        Text(
                          localizeSessionScopeError(l, controller.error!),
                          style: TextStyle(color: scheme.error),
                        ),
                        TextButton(
                          onPressed: () => controller.load(),
                          child: Text(l.refreshAction),
                        ),
                      ],
                      if (data != null) ...[
                        CalendarHeatmap(
                          c: c,
                          accent: accent,
                          data: data,
                          period: controller.period,
                          selected: controller.selected?.date,
                          onSelect: (day) {
                            controller.select(day);
                            showModalBottomSheet<void>(
                              context: context,
                              showDragHandle: true,
                              isScrollControlled: true,
                              backgroundColor: c.surface,
                              builder: (_) => SafeArea(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(day.date, style: serif(c, 24)),
                                      const SizedBox(height: 12),
                                      Text(
                                        day.coverage == 'complete' &&
                                                (day.value(
                                                          'usage_missing_calls',
                                                        ) ??
                                                        0) ==
                                                    0
                                            ? l.calendarComplete
                                            : l.calendarPartial,
                                        style: TextStyle(color: c.ink2),
                                      ),
                                      const SizedBox(height: 20),
                                      CalendarMetrics(
                                        c: c,
                                        accent: scheme.primary,
                                        value: day.value,
                                        details: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(l.calendarLess, style: mono(c, 11)),
                            for (var i = 0; i < 5; i++)
                              Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(3),
                                  color: Color.lerp(
                                    c.surfaceSoft,
                                    accent,
                                    i / 4,
                                  ),
                                  border: Border.all(color: c.surfaceEdge),
                                ),
                              ),
                            Text(l.calendarMore, style: mono(c, 11)),
                            Text(' · ${l.calendarUnknown}', style: mono(c, 11)),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(l.calendarPeriodTotals, style: serif(c, 17)),
                        const SizedBox(height: 10),
                        CalendarMetrics(
                          c: c,
                          accent: scheme.primary,
                          value: data.total,
                        ),
                        if (data.partial)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              l.calendarPartial,
                              style: TextStyle(color: c.ink2, height: 1.5),
                            ),
                          ),
                        if (controller.selected case final day?) ...[
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: c.surfaceSoft,
                              borderRadius: BorderRadius.circular(
                                paper ? 0 : 16,
                              ),
                              border: Border.all(
                                color: accent.withValues(alpha: .4),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.event_outlined,
                                      color: scheme.primary,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(day.date, style: serif(c, 20)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  day.coverage == 'future'
                                      ? l.calendarFuture
                                      : day.coverage == 'complete' &&
                                            (day.value('usage_missing_calls') ??
                                                    0) ==
                                                0
                                      ? l.calendarComplete
                                      : l.calendarPartial,
                                  style: TextStyle(color: c.ink2, height: 1.5),
                                ),
                                const SizedBox(height: 16),
                                CalendarMetrics(
                                  c: c,
                                  accent: scheme.primary,
                                  value: day.value,
                                  details: true,
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Text(
                          l.calendarMetricHelp,
                          style: TextStyle(
                            color: c.ink2,
                            fontSize: 12,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
