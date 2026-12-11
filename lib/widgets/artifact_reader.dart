import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../models/artifact_preview.dart';

/// This reader contains no WebView, JS runtime, external link launcher or image loader.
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
    // Translate only a complete, simple semantic HTML document into inert Flutter text.
    // Anything whose look depends on styles, graphics, forms or resources stays labeled source.
    if (kind == PreviewKind.html && !truncated && text.length <= 65536) {
      final doc = html.parse(text);
      final body = doc.body;
      const tags = {
        'html',
        'head',
        'title',
        'meta',
        'body',
        'p',
        'h1',
        'h2',
        'h3',
        'h4',
        'h5',
        'h6',
        'br',
        'div',
        'span',
        'ul',
        'ol',
        'li',
        'strong',
        'b',
        'em',
        'i',
        'pre',
        'code',
        'article',
        'section',
        'main',
        'header',
        'footer',
        'blockquote',
      };
      if (body != null &&
          doc
              .querySelectorAll('*')
              .every(
                (e) =>
                    tags.contains(e.localName) &&
                    !e.attributes.keys.any(
                      (k) => k == 'style' || k.toString().startsWith('on'),
                    ),
              )) {
        for (final el in body.querySelectorAll(
          'p,h1,h2,h3,h4,h5,h6,br,li,div,section,pre,blockquote',
        )) {
          el.append(dom.Text('\n'));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(zh ? 'HTML 阅读视图' : 'HTML reading view'),
            SelectableText(
              body.text.trim(),
              key: const ValueKey('artifact-preview-text'),
            ),
          ],
        );
      }
    }
    final note = truncated
        ? (zh ? '节选 · 未加载完整文件' : 'Excerpt · not the complete file')
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (note != null) Text(note, key: const ValueKey('preview-excerpt')),
        if (kind == PreviewKind.html)
          Text(
            zh ? 'HTML 源码 · 此视图不运行脚本' : 'HTML source · scripts do not run here',
          ),
        if (kind == PreviewKind.markdown && text.length <= 65536)
          MarkdownBody(
            key: const ValueKey('artifact-preview-text'),
            data: text,
            selectable: true,
            imageBuilder: (uri, title, alt) => Text(
              alt?.isNotEmpty == true ? alt! : (zh ? '[图片]' : '[image]'),
            ),
          )
        else
          SelectableText(text, key: const ValueKey('artifact-preview-text')),
      ],
    );
  }
}
