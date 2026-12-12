import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;

import 'preview_colors.dart';

typedef Properties = Map<String, String>;

/// Only numbers, colors and text properties reach Flutter. No URL loader.
class OfflineStyles {
  final _matches = <dom.Element, Properties>{};
  final _variables = <String, String>{};
  static final _block = RegExp(
    r'(?:^|(?<=[{}]))([^{}]{1,512})\{([^{}]{1,8192})\}',
  );
  static final _selector = RegExp(r'^[\w.#* >-]+$');
  static final _variable = RegExp(r'var\(\s*(--[\w-]+)\s*(?:,\s*([^()]*))?\)');
  static final _important = RegExp(r'\s*!important\s*$', caseSensitive: false);
  static String _stripComments(String sheet) {
    final result = StringBuffer();
    var start = 0;
    while (start < sheet.length) {
      final next = sheet.indexOf('/*', start);
      if (next == -1) {
        result.write(sheet.substring(start));
        break;
      }
      result.write(sheet.substring(start, next));
      final end = sheet.indexOf('*/', next + 2);
      if (end == -1) break;
      start = end + 2;
    }
    return result.toString();
  }

  OfflineStyles(dom.Document document) {
    final rules = <(int, String, Properties)>[];
    var remaining = 65536;
    for (final style in document.querySelectorAll('style')) {
      final sheet = style.text;
      remaining -= sheet.length;
      if (remaining < 0) break;
      for (final block in _block.allMatches(_stripComments(sheet))) {
        final declarations = _parse(block[2]!);
        for (final raw in block[1]!.split(',')) {
          if (rules.length >= 96) break;
          final query = raw.trim() == ':root' ? 'html' : raw.trim();
          if (query.length > 96 ||
              !_selector.hasMatch(query) ||
              query.split(RegExp(r'[\s>]+')).length > 5) {
            continue;
          }
          final weight =
              '#'.allMatches(query).length * 100 +
              '.'.allMatches(query).length * 10 +
              RegExp(r'(?:^|[\s>])\w').allMatches(query).length;
          rules.add((weight * 100 + rules.length, query, declarations));
        }
      }
    }
    rules.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, query, values) in rules) {
      try {
        for (final element in document.querySelectorAll(query)) {
          (_matches[element] ??= {}).addAll(values);
        }
      } on FormatException {
        continue;
      } on UnsupportedError {
        continue;
      }
    }
    for (final el in [document.documentElement, document.body]) {
      if (el != null) {
        for (final e in _raw(el).entries) {
          if (e.key.startsWith('--')) _variables[e.key] = e.value;
        }
      }
    }
  }

  Properties _parse(String? style) {
    final result = <String, String>{};
    if (style == null || style.length > 8192) return result;
    for (final declaration in style.split(';')) {
      final i = declaration.indexOf(':');
      if (i <= 0 || i > 64 || declaration.length > 512) continue;
      final value = declaration
          .substring(i + 1)
          .replaceFirst(_important, '')
          .trim();
      if (value.isEmpty || value.toLowerCase().contains('url(')) continue;
      result[declaration.substring(0, i).trim().toLowerCase()] = value
          .toLowerCase();
      if (result.length >= 48) break;
    }
    return result;
  }

  Properties _raw(dom.Element el) => {
    ...?_matches[el],
    ..._parse(el.attributes['style']),
  };

  Properties of(dom.Element el) => _raw(el).map(
    (key, value) => MapEntry(
      key,
      value.replaceAllMapped(_variable, (m) => _variables[m[1]] ?? m[2] ?? ''),
    ),
  );
}

final _number = RegExp(r'^(-?(?:\d+)?(?:\.\d+)?)(rem|em|px|%|pt)?$');

double? cssNumber(String? raw, {double em = 16, double? percent}) {
  if (raw == null) return null;
  final m = _number.firstMatch(raw.trim());
  if (m == null) return null;
  final n = double.tryParse(m[1]!);
  if (n == null || !n.isFinite || n.abs() > 4096) return null;
  return switch (m[2]) {
    'em' => n * em,
    'rem' => n * 16,
    'pt' => n * 4 / 3,
    '%' => percent == null ? null : n * percent / 100,
    _ => n,
  };
}

const _named = <String, int>{
  'black': 0x000000,
  'white': 0xffffff,
  'navy': 0x000080,
  'red': 0xff0000,
  'pink': 0xffc0cb,
  'blue': 0x0000ff,
  'green': 0x008000,
  'gold': 0xffd700,
  'ivory': 0xfffff0,
  'silver': 0xc0c0c0,
  'gray': 0x808080,
  'grey': 0x808080,
  'purple': 0x800080,
  'orange': 0xffa500,
  'yellow': 0xffff00,
  'teal': 0x008080,
  'beige': 0xf5f5dc,
  'whitesmoke': 0xf5f5f5,
  'snow': 0xfffafa,
  'linen': 0xfaf0e6,
  'brown': 0xa52a2a,
  'rebeccapurple': 0x663399,
  'maroon': 0x800000,
};
final _colors = RegExp(r'#[\da-f]{3,8}\b|rgba?\([\d., /%]+\)|\b[a-z]+\b');

Color? cssColor(String? value) {
  if (value == null) return null;
  if (_named.containsKey(value)) return Color(0xff000000 | _named[value]!);
  if (value == 'transparent') return Colors.transparent;
  if (value.startsWith('#')) {
    var hex = value.substring(1);
    if (hex.length == 3 || hex.length == 4) {
      hex = hex.split('').map((c) => c + c).join();
    }
    if (hex.length == 6) hex += 'ff';
    if (hex.length != 8 || !RegExp(r'^[\da-f]{8}$').hasMatch(hex)) return null;
    return Color(int.parse(hex.substring(6) + hex.substring(0, 6), radix: 16));
  }
  if (value.startsWith('rgb') && value.endsWith(')') && value.contains('(')) {
    final parts = value
        .substring(value.indexOf('(') + 1, value.length - 1)
        .trim()
        .split(RegExp(r'[,\s/]+'));
    if (parts.length != 3 && parts.length != 4) return null;
    final channels = <int>[];
    for (final part in parts) {
      final n = double.tryParse(part.replaceAll('%', ''));
      if (n == null || !n.isFinite) return null;
      final scale = part.endsWith('%')
          ? 2.55
          : channels.length == 3
          ? 255
          : 1;
      channels.add((n * scale).clamp(0, 255).round());
    }
    return Color.fromARGB(
      channels.length == 4 ? channels.last : 255,
      channels[0],
      channels[1],
      channels[2],
    );
  }
  return null;
}

List<Color> cssColors(String? raw) => _colors
    .allMatches(raw ?? '')
    .map((m) => cssColor(m[0]))
    .whereType<Color>()
    .take(8)
    .toList();

EdgeInsets cssInsets(Properties props, String key, {double vertical = 0}) {
  final values =
      props[key]
          ?.split(RegExp(r'\s+'))
          .map((s) => cssNumber(s) ?? 0.0)
          .toList() ??
      [];
  double side(int index, String name) {
    final fallback = values.isEmpty
        ? (index.isEven ? vertical : 0.0)
        : values[index < values.length
              ? index
              : index % 2 < values.length
              ? index % 2
              : 0];
    return (cssNumber(props['$key-$name']) ?? fallback)
        .clamp(0, index.isEven ? 52 : 24)
        .toDouble();
  }

  return EdgeInsets.fromLTRB(
    side(3, 'left'),
    side(0, 'top'),
    side(1, 'right'),
    side(2, 'bottom'),
  );
}

class HtmlStyle {
  const HtmlStyle(
    this.text,
    this.paper, {
    this.align = TextAlign.start,
    this.pre = false,
    this.gradient,
  });
  final TextStyle text;
  final Color paper;
  final TextAlign align;
  final bool pre;
  final Gradient? gradient;

  HtmlStyle child(String tag, Properties css) {
    const sizes = {
      'h1': 28.0,
      'h2': 24.0,
      'h3': 21.0,
      'h4': 18.0,
      'h5': 16.0,
      'h6': 14.0,
      'small': 12.0,
    };
    final bg = css['background-image'] ?? css['background'];
    final stops = cssColors(bg);
    final base = Color.alphaBlend(
      cssColor(css['background-color']) ?? Colors.transparent,
      paper,
    );
    final colors = stops.map((c) => Color.alphaBlend(c, base)).toList();
    final fill = colors.firstOrNull ?? base;
    final isGradient =
        bg != null && bg.contains('gradient(') && colors.length > 1;
    final inherited = text.fontSize ?? 16;
    final size =
        (cssNumber(css['font-size'], em: inherited, percent: inherited) ??
                sizes[tag] ??
                inherited)
            .clamp(10.0, 48.0)
            .toDouble();
    final weight = css['font-weight'];
    final bold = weight == null
        ? sizes.containsKey(tag) && tag != 'small' ||
              {'b', 'strong', 'th'}.contains(tag)
        : weight == 'bold' || (int.tryParse(weight) ?? 0) >= 600;
    final fg = cssColor(css['color']) ?? text.color ?? Colors.black;
    final ink = readableInk(fg, fill, large: size >= 24 || bold && size >= 19);
    final spacing = cssNumber(css['letter-spacing'], em: size);
    final line = css['line-height'];
    final height = line == null
        ? null
        : (double.tryParse(line) ??
                  (cssNumber(line, em: size, percent: size) ?? size * 1.5) /
                      size)
              .clamp(1.05, 2.6)
              .toDouble();
    return HtmlStyle(
      text.copyWith(
        fontSize: size,
        color: ink,
        height: height,
        letterSpacing: spacing?.clamp(-1, 8).toDouble(),
        fontWeight: bold
            ? FontWeight.bold
            : weight != null
            ? FontWeight.normal
            : null,
        fontStyle:
            {'em', 'i', 'cite'}.contains(tag) || css['font-style'] == 'italic'
            ? FontStyle.italic
            : null,
        fontFamily:
            {'pre', 'code', 'kbd'}.contains(tag) ||
                (css['font-family'] ?? '').contains('monospace')
            ? 'monospace'
            : css['font-family']?.endsWith('serif') == true &&
                  !css['font-family']!.endsWith('sans-serif')
            ? 'serif'
            : null,
        decoration:
            {'del', 's', 'strike'}.contains(tag) ||
                css['text-decoration'] == 'line-through'
            ? TextDecoration.lineThrough
            : tag == 'u' || css['text-decoration'] == 'underline'
            ? TextDecoration.underline
            : null,
      ),
      fill,
      gradient: isGradient && colors.every((c) => previewContrast(ink, c) >= 3)
          ? bg.contains('radial-gradient')
                ? RadialGradient(colors: colors)
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: colors,
                  )
          : null,
      align: switch (css['text-align']) {
        'center' => TextAlign.center,
        'right' => TextAlign.right,
        'left' => TextAlign.left,
        'justify' => TextAlign.justify,
        _ => tag == 'center' ? TextAlign.center : align,
      },
      pre: pre || tag == 'pre' || (css['white-space'] ?? '').startsWith('pre'),
    );
  }
}
