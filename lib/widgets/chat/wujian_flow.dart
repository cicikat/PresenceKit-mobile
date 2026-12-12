import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../models/tool_activity.dart';
import '../common_widgets.dart';
import '../reference_typography.dart';
import '../tool_activity_widgets.dart';

/// Card surface for the Wujian chat flow: the prototype draws cards in
/// #fffdfa on the paper background (dark theme: the deeper panel tone).
Color wujianCardColor(YxPalette c) =>
    c.surface.computeLuminance() < .2 ? c.surfaceDeep : c.surface;

/// Shared chrome for the prototype's fold cards (reasoning / activity):
/// card face, 1px line border, radius 10.
BoxDecoration wujianFoldDecoration(YxPalette c) => BoxDecoration(
  color: wujianCardColor(c),
  border: Border.all(color: c.surfaceEdge),
  borderRadius: BorderRadius.circular(10),
);

/// Prototype `.date-stamp`: a quiet centred line at the head of the flow.
class WujianDateStamp extends StatelessWidget {
  const WujianDateStamp({super.key, required this.c});
  final YxPalette c;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 22),
      child: Center(
        child: Text(
          MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
          style: referenceUiText(c, 11, color: c.ink3, spacing: 2.4),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Prototype `.by` line. His messages carry the 24px round avatar; the
/// user's own line is just the plum name plus time, no avatar.
class WujianByLine extends StatelessWidget {
  const WujianByLine({
    super.key,
    required this.c,
    required this.name,
    this.time,
    this.avatarBytes,
    this.user = false,
  });
  final YxPalette c;
  final String name;
  final String? time;
  final Uint8List? avatarBytes;
  final bool user;

  @override
  Widget build(BuildContext context) {
    final nameStyle = referenceUiText(
      c,
      12,
      color: user ? c.character : c.ink2,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!user) ...[
          YxAvatar(
            c: c,
            text: name.isEmpty ? ' ' : name.characters.first,
            imageBytes: avatarBytes,
            size: 24,
            cornerRadius: 12,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            name,
            style: nameStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (time != null && time!.isNotEmpty)
          Text(' · $time', style: referenceUiText(c, 12, color: c.ink3)),
      ],
    );
  }
}

/// Plain, honest empty state for the rebuilt flow: one quiet line, the
/// composer below does the rest. No greeting page.
class WujianChatEmptyState extends StatelessWidget {
  const WujianChatEmptyState({super.key, required this.c});
  final YxPalette c;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Text(
          context.l10n.chatFlowEmptyHint,
          style: referenceUiText(c, 13, color: c.ink3),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Status word for one activity, from the existing l10n mapping.
String wujianActivityStatusWord(AppLocalizations l10n, String status) =>
    switch (status) {
      'success' => l10n.toolActivitySuccess,
      'error' => l10n.toolActivityError,
      'pending_confirmation' => l10n.toolActivityPending,
      'running' => l10n.toolActivityRunning,
      _ => l10n.toolActivityUnknown,
    };

/// Small status glyph for one activity: spinner while running, check on
/// success, error mark on failure, clock for anything unresolved.
Widget wujianActivityStatusIcon(YxPalette c, String status, double size) =>
    switch (status) {
      'running' => SizedBox(
        width: size - 1,
        height: size - 1,
        child: CircularProgressIndicator(strokeWidth: 1.5, color: c.character),
      ),
      'success' => Icon(Icons.check_circle_outline, size: size, color: c.ok),
      'error' => Icon(Icons.error_outline, size: size, color: c.danger),
      _ => Icon(Icons.schedule, size: size, color: c.ink3),
    };

/// The status a whole activity group presents at a glance: anything
/// still live wins (running, then awaiting confirmation), then a
/// failure, then an unknown outcome; success only when all succeeded.
String wujianActivityGroupStatus(List<ToolActivity> activities) {
  var sawError = false;
  var sawUnknown = false;
  for (final activity in activities) {
    switch (activity.status) {
      case 'running':
        return 'running';
      case 'pending_confirmation':
        return 'pending_confirmation';
      case 'error':
        sawError = true;
      case 'success':
        break;
      default:
        sawUnknown = true;
    }
  }
  if (sawError) return 'error';
  if (sawUnknown) return 'unknown';
  return 'success';
}

/// The one line a collapsed activity bar speaks for its group: the
/// activity currently running (or awaiting confirmation) while the
/// group is live; once everything is done, the single activity's own
/// label, or a quiet "{n} tool calls" summary for a finished group.
String wujianActivityGroupHeadline(
  AppLocalizations l10n,
  List<ToolActivity> activities,
) {
  for (final status in const ['running', 'pending_confirmation']) {
    for (final activity in activities) {
      if (activity.status == status) return activity.displayLabel;
    }
  }
  if (activities.length == 1) return activities.first.displayLabel;
  return l10n.toolActivityGroupCount(activities.length);
}

/// One turn's tool activities as a single quiet footnote bar: no card
/// face, no border, type one step below the message body in the faintest
/// ink. Collapsed it shows one representative line; tapping opens the
/// per-activity detail, still in the same quiet register. A lone
/// activity takes the same shape, so the flow stays consistent.
class WujianActivityBar extends StatefulWidget {
  const WujianActivityBar({
    super.key,
    required this.c,
    required this.activities,
    this.initiallyExpanded = false,
  });
  final YxPalette c;
  final List<ToolActivity> activities;
  final bool initiallyExpanded;

  @override
  State<WujianActivityBar> createState() => _WujianActivityBarState();
}

class _WujianActivityBarState extends State<WujianActivityBar> {
  late bool expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final l10n = context.l10n;
    final activities = widget.activities;
    final groupStatus = wujianActivityGroupStatus(activities);
    final headline = wujianActivityGroupHeadline(l10n, activities);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: '$headline: ${wujianActivityStatusWord(l10n, groupStatus)}',
            child: InkWell(
              onTap: () => setState(() => expanded = !expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                child: Row(
                  children: [
                    wujianActivityStatusIcon(c, groupStatus, 14),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        headline,
                        style: referenceUiText(c, 13, color: c.ink3),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 16,
                      color: c.ink3,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            for (final activity in activities)
              Padding(
                padding: const EdgeInsets.only(left: 23, top: 2, bottom: 2),
                child: InkWell(
                  onTap: () => showToolActivityDetails(
                    context,
                    c,
                    activity,
                    wujianActivityStatusWord(l10n, activity.status),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      wujianActivityStatusIcon(c, activity.status, 12),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          activity.displayLabel,
                          style: referenceUiText(c, 12, color: c.ink3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        wujianActivityStatusWord(l10n, activity.status),
                        style: referenceUiText(c, 11, color: c.ink3),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Decorative marks for file bars. A file message picks one glyph from
/// this pool, so the flow feels hand-touched rather than stamped out,
/// while each individual message always wears the same mark.
enum WujianFileMarkGlyph {
  /// Four small diamonds in a square cluster (the prototype's own mark).
  quadDiamonds,

  /// Four-point sparkle star.
  star4,

  /// Single outlined diamond.
  diamond,

  /// Ring of small dots, echoing the Chat tab glyph.
  dotRing,

  /// Outlined triangle.
  triangle,

  /// Crescent moon.
  crescent,
}

/// Stable pool index for [seed]: FNV-1a (32-bit) over the seed's code
/// units, taken modulo the pool size. Pure and platform-independent —
/// the same seed yields the same glyph on every build and rebuild,
/// unlike identity-based hashing.
int wujianFileMarkIndex(String seed) {
  var hash = 0x811c9dc5;
  for (final unit in seed.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash % WujianFileMarkGlyph.values.length;
}

WujianFileMarkGlyph wujianFileMarkGlyphFor(String seed) =>
    WujianFileMarkGlyph.values[wujianFileMarkIndex(seed)];

/// The small mark at the left edge of a file bar, drawn in the theme
/// colour at a quiet alpha. [seed] decides the glyph (see
/// [wujianFileMarkIndex]); the same message always renders the same one.
class WujianFileMark extends StatelessWidget {
  const WujianFileMark({
    super.key,
    required this.c,
    required this.seed,
    this.size = 16,
  });

  final YxPalette c;
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _WujianFileMarkPainter(
        glyph: wujianFileMarkGlyphFor(seed),
        color: c.character.withValues(alpha: .8),
      ),
    );
  }
}

class _WujianFileMarkPainter extends CustomPainter {
  const _WujianFileMarkPainter({required this.glyph, required this.color});

  final WujianFileMarkGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw in a 16-unit box, scaled to the requested size.
    canvas.scale(size.width / 16, size.height / 16);
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case WujianFileMarkGlyph.quadDiamonds:
        for (final center in const [
          Offset(4.2, 4.2),
          Offset(11.8, 4.2),
          Offset(4.2, 11.8),
          Offset(11.8, 11.8),
        ]) {
          canvas.drawPath(_diamondPath(center, 2.1), fill);
        }
      case WujianFileMarkGlyph.star4:
        canvas.drawPath(
          Path()
            ..moveTo(8, 1)
            ..quadraticBezierTo(9.6, 6.4, 15, 8)
            ..quadraticBezierTo(9.6, 9.6, 8, 15)
            ..quadraticBezierTo(6.4, 9.6, 1, 8)
            ..quadraticBezierTo(6.4, 6.4, 8, 1)
            ..close(),
          fill,
        );
      case WujianFileMarkGlyph.diamond:
        canvas.drawPath(_diamondPath(const Offset(8, 8), 6.4), stroke);
      case WujianFileMarkGlyph.dotRing:
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          canvas.drawCircle(
            Offset(8 + 5.4 * math.cos(angle), 8 + 5.4 * math.sin(angle)),
            1.15,
            fill,
          );
        }
      case WujianFileMarkGlyph.triangle:
        canvas.drawPath(
          Path()
            ..moveTo(8, 2.2)
            ..lineTo(14.2, 13)
            ..lineTo(1.8, 13)
            ..close(),
          stroke,
        );
      case WujianFileMarkGlyph.crescent:
        final outer = Path()
          ..addOval(Rect.fromCircle(center: const Offset(8, 8), radius: 6.4));
        final cut = Path()
          ..addOval(Rect.fromCircle(center: const Offset(11, 6), radius: 5.2));
        canvas.drawPath(
          Path.combine(PathOperation.difference, outer, cut),
          fill,
        );
    }
  }

  Path _diamondPath(Offset center, double half) => Path()
    ..moveTo(center.dx, center.dy - half)
    ..lineTo(center.dx + half, center.dy)
    ..lineTo(center.dx, center.dy + half)
    ..lineTo(center.dx - half, center.dy)
    ..close();

  @override
  bool shouldRepaint(_WujianFileMarkPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}

/// Rounded container bar for a file message, modelled on the prototype's
/// "synced to space" strip: full width of the message column, the shared
/// fold-card chrome, a small pooled mark at the left and the file's own
/// content beside it. When [inkKey] or [onTap] is given the bar is one
/// tappable surface (a null [onTap] renders it disabled, e.g. mid-load).
class WujianFileBar extends StatelessWidget {
  const WujianFileBar({
    super.key,
    required this.c,
    required this.seed,
    required this.child,
    this.onTap,
    this.inkKey,
  });

  final YxPalette c;

  /// Seed for the mark pool: his files use the artifact id, mine use the
  /// filename — either way the mark is stable per message.
  final String seed;
  final Widget child;
  final VoidCallback? onTap;
  final Key? inkKey;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: WujianFileMark(c: c, seed: seed),
          ),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      decoration: wujianFoldDecoration(c),
      child: inkKey == null && onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: inkKey,
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: content,
              ),
            ),
    );
  }
}
