import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;

import 'offline_html_style.dart';

const ignoredHtmlTags = {
  'script',
  'style',
  'noscript',
  'template',
  'svg',
  'math',
  'canvas',
  'iframe',
  'object',
  'embed',
  'audio',
  'video',
  'input',
  'textarea',
  'select',
  'head',
  'link',
  'base',
  'meta',
  'frame',
  'applet',
  'source',
  'track',
};

const _blocks = {
  'article',
  'div',
  'main',
  'section',
  'nav',
  'aside',
  'summary',
  'footer',
  'header',
  'blockquote',
  'p',
  'li',
  'ul',
  'ol',
  'table',
  'tbody',
  'thead',
  'tfoot',
  'tr',
  'th',
  'td',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'pre',
  'hr',
  'figure',
  'figcaption',
  'center',
  'address',
  'dl',
  'dd',
  'dt',
  'details',
};

bool hiddenHtml(dom.Element node) =>
    ignoredHtmlTags.contains(node.localName) ||
    node.attributes.containsKey('hidden') ||
    node.attributes['aria-hidden'] == 'true';

bool _hidden(Properties css) =>
    css['display'] == 'none' ||
    css['visibility'] == 'hidden' ||
    css['opacity'] == '0';

Widget? styledHtml(dom.Document doc, ThemeData theme) {
  final root = doc.body;
  if (root == null) return null;
  var count = 0;
  var styled = false;
  final pending = <(dom.Node, int)>[(doc, 0)];
  while (pending.isNotEmpty) {
    final (node, depth) = pending.removeLast();
    if (++count > 2400 ||
        depth > 36 ||
        pending.length > 2400 ||
        node.nodes.length > 2400) {
      return null;
    }
    if (node is dom.Element &&
        (node.localName == 'style' ||
            node.attributes.containsKey('style') ||
            (_blocks.contains(node.localName) &&
                !{'div', 'p'}.contains(node.localName)) ||
            {
                  'em',
                  'i',
                  'b',
                  'strong',
                  'u',
                  'a',
                  'code',
                  'img',
                  'span',
                  'small',
                  'mark',
                }.contains(node.localName) &&
                (node.localName != 'img' ||
                    node.attributes.containsKey('alt')))) {
      styled = true;
    }
    pending.addAll(node.nodes.map((child) => (child, depth + 1)));
  }
  if (!styled) return null;
  final renderer = _Document(OfflineStyles(doc));
  final page = HtmlStyle(
    theme.textTheme.bodyMedium!.copyWith(
      color: theme.colorScheme.onSurface,
      fontSize: 16,
      height: 1.55,
    ),
    theme.colorScheme.surface,
  );
  return renderer.block(
    root,
    page.child('html', renderer.styles.of(doc.documentElement!)),
  );
}

class _Document {
  _Document(this.styles);
  final OfflineStyles styles;

  Widget? block(dom.Element el, HtmlStyle parent) {
    if (hiddenHtml(el)) return null;
    final tag = el.localName ?? '';
    final css = styles.of(el);
    if (_hidden(css)) return null;
    if (tag == 'hr') {
      return Divider(color: parent.text.color?.withValues(alpha: .35));
    }
    final style = parent.child(tag, css);
    final children = <Widget>[];
    final spans = <TextSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      if (spans.any((s) => s.text!.trim().isNotEmpty)) {
        final plain = spans.length == 1 && spans.first.style == style.text;
        children.add(
          plain
              ? SelectableText(
                  spans.first.text!,
                  style: style.text,
                  textAlign: style.align,
                )
              : SelectableText.rich(
                  TextSpan(style: style.text, children: List.of(spans)),
                  textAlign: style.align,
                ),
        );
      }
      spans.clear();
    }

    if (tag == 'li') {
      final ol = el.parent;
      final n = ol?.localName == 'ol' ? ol!.children.indexOf(el) + 1 : 0;
      spans.add(TextSpan(text: n > 0 ? '$n. ' : '• ', style: style.text));
    }
    for (final node in el.nodes) {
      if (node is dom.Element &&
          (_blocks.contains(node.localName) ||
              styles.of(node)['display'] == 'block')) {
        flush();
        final child = block(node, style);
        if (child != null) children.add(child);
      } else {
        inline(node, style, spans);
      }
    }
    flush();
    if (children.isEmpty) return null;
    final horizontal =
        tag == 'tr' ||
        (css['display'] == 'flex' && css['flex-direction'] != 'column') ||
        (css['display'] == 'grid' && css['grid-template-columns'] != null);
    final gap = (cssNumber(css['gap']) ?? 0).clamp(0.0, 16.0).toDouble();
    final body = children.length == 1
        ? children.first
        : horizontal && children.length <= 4
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [for (final item in children) Expanded(child: item)],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: children,
          );
    final rule = css['border'];
    final borderColor =
        cssColors(rule).firstOrNull ?? style.text.color!.withValues(alpha: .25);
    final border = rule != null && rule != 'none' && rule != '0'
        ? Border.all(
            color: borderColor,
            width: (cssNumber(rule.split(' ').first) ?? 1)
                .clamp(0, 5)
                .toDouble(),
          )
        : tag == 'blockquote'
        ? Border(left: BorderSide(width: 3, color: borderColor))
        : {'td', 'th'}.contains(tag)
        ? Border.all(color: borderColor, width: .5)
        : null;
    final inset = cssInsets(css, 'padding');
    final margin = cssInsets(
      css,
      'margin',
      vertical: RegExp(r'^h[1-6]$').hasMatch(tag)
          ? 10
          : {'blockquote', 'p', 'pre', 'li'}.contains(tag)
          ? 5
          : 0,
    );
    final pad = inset != EdgeInsets.zero
        ? inset
        : tag == 'blockquote'
        ? const EdgeInsets.only(left: 12)
        : {'td', 'th', 'pre'}.contains(tag)
        ? const EdgeInsets.all(5)
        : EdgeInsets.zero;
    return Container(
      margin: margin,
      padding: pad,
      decoration: BoxDecoration(
        color:
            style.gradient == null &&
                (tag == 'body' ||
                    parent.paper != style.paper ||
                    parent.gradient != null && css.containsKey('background'))
            ? style.paper
            : null,
        gradient: style.gradient,
        border: border,
        borderRadius: border?.isUniform == false
            ? null
            : BorderRadius.circular(
                (cssNumber(css['border-radius']) ?? 0).clamp(0, 40).toDouble(),
              ),
      ),
      child: body,
    );
  }

  void inline(dom.Node node, HtmlStyle parent, List<TextSpan> spans) {
    if (node is dom.Text) {
      var value = parent.pre
          ? node.data
          : node.data.replaceAll(RegExp(r'[\n\t\r ]+'), ' ');
      if (!parent.pre && spans.isEmpty) value = value.trimLeft();
      if (value.isNotEmpty) {
        spans.add(TextSpan(text: value, style: parent.text));
      }
      return;
    }
    if (node is! dom.Element || hiddenHtml(node)) return;
    final css = styles.of(node);
    if (_hidden(css)) return;
    final tag = node.localName ?? '';
    if (tag == 'br') {
      spans.add(TextSpan(text: '\n', style: parent.text));
      return;
    }
    if (tag == 'img') {
      final alt = node.attributes['alt']?.trim();
      if (alt != null && alt.isNotEmpty) {
        spans.add(TextSpan(text: alt, style: parent.text));
      }
      return;
    }
    var style = parent.child(tag, css);
    if (style.paper != parent.paper) {
      style = HtmlStyle(
        style.text.copyWith(backgroundColor: style.paper),
        style.paper,
        pre: style.pre,
      );
    }
    for (final sub in node.nodes) {
      inline(sub, style, spans);
    }
  }
}
