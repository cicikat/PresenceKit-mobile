import 'package:flutter/material.dart';
import '../../models/app_models.dart';
import '../../l10n/l10n.dart';
import '../../widgets/common_widgets.dart';

class OemBackgroundGuide extends StatelessWidget {
  const OemBackgroundGuide({
    super.key,
    required this.c,
    required this.appDisplayName,
  });

  final YxPalette c;
  final String appDisplayName;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text(context.l10n.notificationBackgroundHelp),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        Text(
          context.l10n.oemBackgroundGuide(appDisplayName),
          style: TextStyle(fontSize: 13, height: 1.45, color: c.ink2),
        ),
      ],
    );
  }
}

class CapabilityRow extends StatelessWidget {
  const CapabilityRow({
    super.key,
    required this.c,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.actionLabel,
    this.onPressed,
    this.trailing,
  });

  final YxPalette c;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final String actionLabel;
  final VoidCallback? onPressed;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final controls =
        trailing ??
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            YxStatusPill(c: c, enabled: enabled),
            if (onPressed != null) ...[
              const SizedBox(width: 8),
              OutlinedButton(onPressed: onPressed, child: Text(actionLabel)),
            ],
          ],
        );
    return LayoutBuilder(
      builder: (context, constraints) {
        final label = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: c.ink2, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: serif(c, 16, weight: FontWeight.w500)),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.ink3,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.surfaceEdge)),
          ),
          child:
              (constraints.maxWidth < 360 ||
                      MediaQuery.textScalerOf(context).scale(16) > 24) &&
                  (onPressed != null ||
                      trailing != null && trailing is! SizedBox)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: controls),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: 12),
                    controls,
                  ],
                ),
        );
      },
    );
  }
}

class YxStatusPill extends StatelessWidget {
  const YxStatusPill({
    super.key,
    required this.c,
    required this.enabled,
    this.waiting = false,
    this.enabledLabel,
    this.disabledLabel,
    this.waitingLabel,
  });

  final YxPalette c;
  final bool enabled;
  final bool waiting;
  final String? enabledLabel;
  final String? disabledLabel;
  final String? waitingLabel;

  @override
  Widget build(BuildContext context) {
    final text = waiting
        ? waitingLabel ?? context.l10n.checkingStatus
        : enabled
        ? enabledLabel ?? context.l10n.enabledStatus
        : disabledLabel ?? context.l10n.disabledStatus;
    final color = waiting
        ? c.warn
        : enabled
        ? c.ok
        : c.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(1),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: mono(c, 10, color: color, weight: FontWeight.w700),
      ),
    );
  }
}
