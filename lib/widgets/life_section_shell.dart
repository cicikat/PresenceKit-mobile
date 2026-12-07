import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'common_widgets.dart';

/// A single fixed navigation owner for the five life contents. Standalone
/// pages keep their existing headers outside this scope.
class LifeSectionShell extends StatelessWidget {
  const LifeSectionShell({
    super.key,
    required this.c,
    required this.route,
    required this.onRoute,
    required this.child,
  });
  final YxPalette c;
  final AppRoute route;
  final ValueChanged<AppRoute> onRoute;
  final Widget child;

  static bool contains(AppRoute route) => const {
    AppRoute.lifeHub,
    AppRoute.conversationCalendar,
    AppRoute.lifeRecords,
    AppRoute.diary,
    AppRoute.garden,
  }.contains(route);

  static bool isEmbedded(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LifeSectionScope>() != null;

  @override
  Widget build(BuildContext context) => _LifeSectionScope(
    child: PopScope(
      canPop: route == AppRoute.lifeHub,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && route != AppRoute.lifeHub) onRoute(AppRoute.lifeHub);
      },
      child: Column(
        children: [
          LifeNavigationBar(c: c, route: route, onRoute: onRoute),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

class _LifeSectionScope extends InheritedWidget {
  const _LifeSectionScope({required super.child});
  @override
  bool updateShouldNotify(_LifeSectionScope oldWidget) => false;
}

class LifeNavigationBar extends StatelessWidget {
  const LifeNavigationBar({
    super.key,
    required this.c,
    required this.route,
    required this.onRoute,
  });
  final YxPalette c;
  final AppRoute route;
  final ValueChanged<AppRoute> onRoute;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final entries = <(IconData, String, AppRoute)>[
      (Icons.auto_awesome_outlined, l.lifeMemoryTab, AppRoute.lifeHub),
      (
        Icons.schedule_outlined,
        l.lifeCalendarTab,
        AppRoute.conversationCalendar,
      ),
      (Icons.receipt_long_outlined, l.lifeRecordsTab, AppRoute.lifeRecords),
      (Icons.menu_book_outlined, l.lifeDiaryTab, AppRoute.diary),
      (Icons.local_florist_outlined, l.lifeGardenTab, AppRoute.garden),
    ];
    return Material(
      color: c.surface,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = mono(c, 10, weight: FontWeight.w600);
          final scaler = MediaQuery.textScalerOf(context);
          final scrollable = entries.any((entry) {
            final painter = TextPainter(
              text: TextSpan(text: entry.$2, style: style),
              textDirection: Directionality.of(context),
              textScaler: scaler,
            )..layout();
            final width = painter.width;
            painter.dispose();
            return width + 16 > constraints.maxWidth / entries.length;
          });
          return DefaultTabController(
            key: ValueKey(route),
            length: entries.length,
            initialIndex: entries.indexWhere((entry) => entry.$3 == route),
            child: TabBar(
              isScrollable: scrollable,
              tabAlignment: scrollable ? TabAlignment.start : TabAlignment.fill,
              labelColor: c.character,
              unselectedLabelColor: c.ink2,
              labelStyle: style,
              unselectedLabelStyle: style.copyWith(fontWeight: FontWeight.w400),
              indicatorColor: c.character,
              dividerColor: c.surfaceEdge,
              labelPadding: const EdgeInsets.symmetric(horizontal: 8),
              onTap: (index) {
                final target = entries[index].$3;
                if (target != route) onRoute(target);
              },
              tabs: [
                for (final (icon, label, target) in entries)
                  Tab(
                    key: ValueKey('life-tab-${target.name}'),
                  height: 19 + 4 + scaler.scale(style.fontSize ?? 10) * 1.3 + 16,
                    icon: Icon(icon, size: 19),
                    iconMargin: const EdgeInsets.only(bottom: 4),
                    text: label,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
