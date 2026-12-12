import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../l10n/l10n.dart';
import 'offline_html_view.dart';
import 'preview_colors.dart';
import '../models/artifact_preview.dart';

String htmlReadingText(String source) {
  if (source.length > 1024 * 1024) return '';
  try {
    return _readingText(html.parse(source).body);
  } on Object {
    return '';
  }
}

String _readingText(dom.Element? root) {
  if (root == null) return '';
  const paragraphs = {
    'p',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'li',
    'div',
    'section',
    'br',
    'pre',
    'blockquote',
    'article',
    'header',
    'footer',
    'main',
    'tr',
  };
  final text = StringBuffer();
  final pending = <(dom.Node, bool)>[(root, false)];
  while (pending.isNotEmpty) {
    final (node, closing) = pending.removeLast();
    if (node is dom.Text) {
      text.write(node.data);
      continue;
    }
    if (node is! dom.Element) continue;
    final tag = node.localName;
    if (hiddenHtml(node)) {
      continue;
    }
    if (paragraphs.contains(tag)) text.writeln();
    if (closing) {
      if (tag == 'td' || tag == 'th') text.write(' ');
      continue;
    }
    pending.add((node, true));
    for (final child in node.nodes.reversed) {
      pending.add((child, false));
    }
  }
  return text.toString().replaceAll(RegExp(r'\n[\t \n]+\n'), '\n\n').trim();
}

class ArtifactReader extends StatelessWidget {
  const ArtifactReader({
    super.key,
    required this.kind,
    required this.text,
    this.truncated = false,
  });
  final PreviewKind kind;
  final String text;
  final bool truncated;
  @override
  Widget build(BuildContext context) {
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    final theme = Theme.of(context);
    final paper = theme.colorScheme.surface;
    final ink = readableInk(theme.colorScheme.onSurface, paper);
    final muted = Color.alphaBlend(ink.withValues(alpha: .075), paper);
    final codeInk = readableInk(ink, muted);
    final textStyle = theme.textTheme.bodyMedium!.copyWith(
      color: ink,
      height: 1.5,
    );
    String body = text;
    Widget? rendered;
    if (kind == PreviewKind.html) {
      body = '';
      if (text.length <= 1024 * 1024) {
        try {
          final doc = html.parse(text);
          body = _readingText(doc.body);
          if (text.length <= 256 * 1024) rendered = styledHtml(doc, theme);
        } on Object {
          rendered = null;
        }
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (truncated)
          Text(
            zh ? '节选 · 未载入完整文件' : 'Excerpt · not the complete file',
            key: const ValueKey('preview-excerpt'),
          ),
        if (rendered != null)
          SizedBox(
            key: const ValueKey('artifact-preview-text'),
            width: double.infinity,
            child: rendered,
          )
        else if (kind == PreviewKind.html && body.isEmpty)
          Text(context.l10n.studioPreviewUnavailable)
        else if (kind == PreviewKind.markdown && body.length <= 65536)
          MarkdownBody(
            key: const ValueKey('artifact-preview-text'),
            data: body,
            styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
              p: textStyle,
              a: textStyle.copyWith(
                color: readableInk(theme.colorScheme.primary, paper),
                decoration: TextDecoration.underline,
              ),
              tableHead: textStyle.copyWith(fontWeight: FontWeight.bold),
              tableBody: textStyle,
              blockquote: textStyle.copyWith(color: codeInk),
              blockquoteDecoration: BoxDecoration(color: muted),
              code: textStyle.copyWith(
                fontFamily: 'monospace',
                color: codeInk,
                backgroundColor: muted,
              ),
              codeblockDecoration: BoxDecoration(color: muted),
            ),
            selectable: true,
            imageBuilder: (uri, title, alt) => Text(
              alt?.isNotEmpty == true ? alt! : (zh ? '[图片]' : '[image]'),
            ),
          )
        else
          SelectableText(
            body,
            style: textStyle,
            key: const ValueKey('artifact-preview-text'),
          ),
      ],
    );
  }
}
