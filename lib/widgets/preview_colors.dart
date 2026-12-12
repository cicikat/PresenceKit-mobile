import 'package:flutter/material.dart';

double previewContrast(Color fg, Color bg) {
  final a = Color.alphaBlend(fg, bg).computeLuminance();
  final b = bg.computeLuminance();
  return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
}

Color readableInk(Color fg, Color bg, {bool large = false}) {
  if (previewContrast(fg, bg) >= (large ? 3 : 4.5)) return fg;
  return bg.computeLuminance() > .179 ? Colors.black : Colors.white;
}

ThemeData previewTheme(ThemeData theme, Color? surface) {
  final paper = Color.alphaBlend(
    surface ?? theme.colorScheme.surface,
    theme.colorScheme.surface,
  );
  final ink = readableInk(theme.colorScheme.onSurface, paper);
  final accent = readableInk(theme.colorScheme.primary, paper);
  return theme.copyWith(
    colorScheme: theme.colorScheme.copyWith(
      surface: paper,
      onSurface: ink,
      primary: accent,
      onSurfaceVariant: ink,
      brightness: ThemeData.estimateBrightnessForColor(paper),
    ),
    iconTheme: theme.iconTheme.copyWith(color: ink),
    textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
    dividerColor: ink.withValues(alpha: .22),
  );
}
