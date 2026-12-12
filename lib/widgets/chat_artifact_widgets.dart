import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../models/chat_artifact.dart';
import 'artifact_reader.dart';
import '../models/backend_exception.dart';
import '../models/ui_layout.dart';
import '../services/chat_artifact_saver.dart';
import 'chat/wujian_flow.dart';
import 'reference_typography.dart';
import 'common_widgets.dart';
import 'chat_image.dart';
import 'conversation_presentation.dart';
import '../l10n/l10n.dart';

typedef ArtifactFetcher =
    Future<Uint8List> Function(
      ChatArtifact artifact, {
      void Function(int received, int? total)? onProgress,
    });

String formatArtifactSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// 角色发送的文件消息：内容露在前面——图片直接是图片本身（无框），
/// 文件则收进一条圆角容器条：左侧一枚池选小标志，条内露正文前几行
/// 预览，其余类型是小标志+文件名一行。大小/类型等元信息不单独成行。
class ArtifactMessage extends StatelessWidget {
  const ArtifactMessage({
    super.key,
    required this.c,
    required this.artifacts,
    required this.fetch,
    this.bubbleOpacity = 1,
    this.saver = const ChatArtifactSaver(),
    this.senderName,
    this.senderAvatarBytes,
    this.senderTime,
  });

  final YxPalette c;
  final List<ChatArtifact> artifacts;
  final ArtifactFetcher fetch;
  final double bubbleOpacity;
  final ChatArtifactSaver saver;
  final String? senderName;
  final Uint8List? senderAvatarBytes;
  final String? senderTime;

  @override
  Widget build(BuildContext context) {
    final letter =
        ConversationPresentation.dailyOf(context) == DailyLayout.letter;
    return Padding(
      padding: letter
          ? const EdgeInsets.only(bottom: 24)
          : const EdgeInsets.only(left: 36, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (letter && senderName != null) ...[
            WujianByLine(
              c: c,
              name: senderName!,
              time: senderTime,
              avatarBytes: senderAvatarBytes,
            ),
            const SizedBox(height: 9),
          ],
          for (final a in artifacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ArtifactCard(
                key: ValueKey('artifact-${a.id}'),
                c: c,
                artifact: a,
                fetch: fetch,
                bubbleOpacity: bubbleOpacity,
                saver: saver,
              ),
            ),
        ],
      ),
    );
  }
}

class ArtifactCard extends StatefulWidget {
  const ArtifactCard({
    super.key,
    required this.c,
    required this.artifact,
    required this.fetch,
    this.bubbleOpacity = 1,
    this.saver = const ChatArtifactSaver(),
  });

  final YxPalette c;
  final ChatArtifact artifact;
  final ArtifactFetcher fetch;
  final double bubbleOpacity;
  final ChatArtifactSaver saver;

  @override
  State<ArtifactCard> createState() => _ArtifactCardState();
}

class _ArtifactCardState extends State<ArtifactCard> {
  Uint8List? _imageBytes;
  String? _text;
  @override
  void initState() {
    super.initState();
    if (widget.artifact.isImage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadImage());
    } else if (widget.artifact.isTextLike) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadText());
    }
  }

  @override
  void didUpdateWidget(covariant ArtifactCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artifact.id != widget.artifact.id) {
      _imageBytes = null;
      _text = null;
      _imageEpoch++;
      if (widget.artifact.isImage) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _loadImage());
      } else if (widget.artifact.isTextLike) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _loadText());
      }
    }
  }

  int _imageEpoch = 0;
  Future<void> _loadImage() async {
    if (!mounted) return;
    final epoch = _imageEpoch;
    final bytes = await _load();
    if (!mounted || epoch != _imageEpoch) return;
    if (bytes != null) setState(() => _imageBytes = bytes);
  }

  Future<void> _loadText() async {
    if (!mounted) return;
    final epoch = _imageEpoch;
    final bytes = await _load();
    if (!mounted || epoch != _imageEpoch) return;
    if (bytes != null) {
      setState(() => _text = utf8.decode(bytes, allowMalformed: true));
    }
  }

  /// In-flow preview: the first lines of the file's own content. HTML
  /// sources are reduced to their visible text (tags stripped) so the
  /// flow shows content, not markup.
  String _previewOf(String raw) {
    var text = raw.length > 8192 ? raw.substring(0, 8192) : raw;
    final name = widget.artifact.filename.toLowerCase();
    final mime = widget.artifact.mime.toLowerCase();
    if (mime.contains('html') ||
        name.endsWith('.html') ||
        name.endsWith('.htm')) {
      text = text
          .replaceAll(
            RegExp(r'<script[\s\S]*?</script>', caseSensitive: false),
            ' ',
          )
          .replaceAll(
            RegExp(r'<style[\s\S]*?</style>', caseSensitive: false),
            ' ',
          )
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll('&nbsp;', ' ')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&amp;', '&')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      return text;
    }
    return text
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .take(4)
        .join('\n');
  }

  bool _busy = false;
  double? _progress;
  String? _notice;
  bool _noticeIsError = false;

  void _setNotice(String text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _notice = text;
      _noticeIsError = error;
    });
  }

  Future<Uint8List?> _load() async {
    setState(() {
      _busy = true;
      _progress = null;
      _notice = null;
    });
    try {
      return await widget.fetch(
        widget.artifact,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _progress = total != null && total > 0 ? received / total : null;
          });
        },
      );
    } on BackendException catch (e) {
      _setNotice(e.message, error: true);
    } catch (_) {
      _setNotice('获取文件失败，请稍后重试', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return null;
  }

  Future<void> _preview() async {
    final bytes = await _load();
    if (bytes == null || !mounted) return;
    if (!widget.artifact.isTextLike) {
      _setNotice('此类型暂不支持应用内预览，请下载后查看', error: true);
      return;
    }
    String? text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = null;
    }
    final decoded = text;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.c.surface,
        title: Text(
          widget.artifact.filename,
          style: mono(widget.c, 12, color: widget.c.ink1),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: decoded == null
                ? Text(
                    Localizations.localeOf(ctx).languageCode == "zh"
                        ? "编码不支持，可保存原件。"
                        : "Unsupported encoding. Save the original instead.",
                  )
                : ArtifactReader(
                    text: decoded,
                    kind: widget.artifact.displayKind,
                  ),
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('artifact-download'),
            onPressed: () {
              Navigator.of(ctx).pop();
              unawaited(_download(original: bytes));
            },
            child: const Text('下载'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _download({Uint8List? original}) async {
    final a = widget.artifact;
    final bytes = original ?? _imageBytes ?? await _load();
    if (bytes == null || !mounted) return;
    if (!widget.saver.available) {
      _setNotice(context.l10n.artifactSaveUnavailable, error: true);
      return;
    }
    final saved = await widget.saver.saveBytes(
      filename: a.filename,
      mime: a.mime,
      bytes: bytes,
    );
    if (!mounted) return;
    _setNotice(
      saved ? context.l10n.artifactSaved : context.l10n.artifactSaveCancelled,
      error: !saved,
    );
  }

  List<Widget> _statusWidgets(YxPalette c) => [
    if (_busy)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(
          key: const ValueKey('artifact-progress'),
          value: _progress,
          minHeight: 2,
        ),
      ),
    if (_notice != null)
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          _notice!,
          key: const ValueKey('artifact-notice'),
          style: mono(c, 10, color: _noticeIsError ? c.danger : c.ink2),
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final a = widget.artifact;
    final letter =
        ConversationPresentation.dailyOf(context) == DailyLayout.letter;
    final maxWidth = letter ? double.infinity : 300.0;

    // Images stand on their own: no card, no filename, no buttons.
    if (a.isImage) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_imageBytes != null)
              GestureDetector(
                onLongPress: () => _download(original: _imageBytes),
                child: ChatImage(bytes: _imageBytes!),
              )
            else if (_busy)
              const SizedBox(
                width: 100,
                height: 70,
                child: Center(child: CircularProgressIndicator()),
              ),
            ..._statusWidgets(c),
            if (_imageBytes == null && !_busy)
              TextButton(
                onPressed: _loadImage,
                child: Text(context.l10n.artifactImageRetry),
              ),
          ],
        ),
      );
    }

    // Text-like files lead with their own content: the first lines sit
    // inside the file bar next to its pooled mark; tapping the bar opens
    // the full-text preview.
    final preview = _text == null ? '' : _previewOf(_text!);
    if (a.isTextLike && preview.isNotEmpty) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            WujianFileBar(
              c: c,
              seed: a.id,
              inkKey: const ValueKey('artifact-preview'),
              onTap: _busy ? null : _preview,
              child: Text(
                preview,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: referenceUiText(c, 15, height: 1.75, color: c.ink1),
              ),
            ),
            ..._statusWidgets(c),
          ],
        ),
      );
    }

    // Everything else (PDF, non-previewable text, or a text load that
    // failed) falls back to the lightest bar: the pooled mark and the
    // filename on one line. Tapping runs the existing action — full
    // preview for previewable text, download otherwise.
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          WujianFileBar(
            c: c,
            seed: a.id,
            inkKey: const ValueKey('artifact-download'),
            onTap: _busy ? null : (a.isTextLike ? _preview : () => _download()),
            child: Text(
              a.isTextLike
                  ? a.filename
                  : (Localizations.localeOf(context).languageCode == "zh"
                        ? "${a.filename} · 仅下载原件"
                        : "${a.filename} · Original download only"),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: referenceUiText(c, 14.5, color: c.ink1),
            ),
          ),
          ..._statusWidgets(c),
        ],
      ),
    );
  }
}
