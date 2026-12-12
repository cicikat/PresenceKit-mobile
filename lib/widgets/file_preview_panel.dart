import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'preview_colors.dart';

class FilePreviewPanel extends StatefulWidget {
  const FilePreviewPanel({
    super.key,
    required this.title,
    required this.body,
    this.surface,
    this.onDownload,
    this.downloadKey = const ValueKey('artifact-download'),
  });

  final String title;
  final Widget body;
  final Color? surface;
  final VoidCallback? onDownload;
  final Key downloadKey;

  @override
  State<FilePreviewPanel> createState() => _FilePreviewPanelState();
}

class _FilePreviewPanelState extends State<FilePreviewPanel> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final theme = previewTheme(Theme.of(context), widget.surface);
    return Theme(
      data: theme,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        surfaceTintColor: Colors.transparent,
        backgroundColor: theme.colorScheme.surface,
        child: SizedBox(
          width: window.width < 900 ? window.width - 24 : 860,
          height: window.height * .88,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ),
                    if (widget.onDownload case final VoidCallback download)
                      IconButton(
                        key: widget.downloadKey,
                        tooltip: context.l10n.artifactDownloadOriginal,
                        color: theme.colorScheme.onSurface,
                        iconSize: 19,
                        onPressed: download,
                        icon: const Icon(Icons.download_outlined),
                      ),
                    IconButton(
                      key: const ValueKey('file-preview-close'),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonLabel,
                      color: theme.colorScheme.onSurface,
                      iconSize: 19,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Scrollbar(
                  thickness: 3,
                  radius: const Radius.circular(4),
                  controller: _scroll,
                  child: SingleChildScrollView(
                    key: const ValueKey('file-preview-scroll'),
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                    child: DefaultTextStyle(
                      style: theme.textTheme.bodyMedium!,
                      child: widget.body,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
