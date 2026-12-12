import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../l10n/l10n.dart';
import '../models/artifact_preview.dart';

/// Extract only inert document text. Never instantiate resource, styling, or
/// script-bearing nodes as Flutter widgets.
String htmlReadingText(String source) {
  if (source.length > 1024 * 1024) return '';
  final root = html.parse(source).body;
  if (root == null) return '';
  const ignored = {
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
  };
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
    if (ignored.contains(tag) ||
        node.attributes.containsKey('hidden') ||
        node.attributes['aria-hidden'] == 'true') {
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
    final body = kind == PreviewKind.html ? htmlReadingText(text) : text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (truncated)
          Text(
            zh ? '节选 · 未载入完整文件' : 'Excerpt · not the complete file',
            key: const ValueKey('preview-excerpt'),
          ),
        if (kind == PreviewKind.html && body.isEmpty)
          Text(context.l10n.studioPreviewUnavailable)
        else if (kind == PreviewKind.markdown && body.length <= 65536)
          MarkdownBody(
            key: const ValueKey('artifact-preview-text'),
            data: body,
            selectable: true,
            imageBuilder: (uri, title, alt) => Text(
              alt?.isNotEmpty == true ? alt! : (zh ? '[图片]' : '[image]'),
            ),
          )
        else
          SelectableText(body, key: const ValueKey('artifact-preview-text')),
      ],
    );
  }
}
