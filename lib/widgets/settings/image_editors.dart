import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../common_widgets.dart';
import '../image_crop_viewport.dart';

/// Avatar cropping and chat-background editors, split out of
/// settings_editor_widgets.dart (salvaged from PR #32). The shared
/// settings controls (SettingsRow, PromptOptionChips, AttachSheet)
/// live in settings_editor_controls.dart; both are re-exported by the
/// settings_editor_widgets.dart barrel so existing imports keep working.
class AvatarCropDialog extends StatefulWidget {
  const AvatarCropDialog({super.key, required this.c, required this.bytes});

  final YxPalette c;
  final Uint8List bytes;

  @override
  State<AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class ChatBackgroundDraft {
  const ChatBackgroundDraft({
    required this.bytes,
    required this.blur,
    required this.opacity,
  });

  final Uint8List bytes;
  final double blur;
  final double opacity;
}

class ChatBackgroundEditorDialog extends StatefulWidget {
  const ChatBackgroundEditorDialog({
    super.key,
    required this.c,
    required this.bytes,
    required this.initialBlur,
    required this.initialOpacity,
  });

  final YxPalette c;
  final Uint8List bytes;
  final double initialBlur;
  final double initialOpacity;

  @override
  State<ChatBackgroundEditorDialog> createState() =>
      _ChatBackgroundEditorDialogState();
}

class _ChatBackgroundEditorDialogState
    extends State<ChatBackgroundEditorDialog> {
  final _cropKey = GlobalKey<ImageCropViewportState>();
  late double _blur;
  late double _opacity;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _blur = widget.initialBlur.clamp(0, 24);
    _opacity = widget.initialOpacity.clamp(0.35, 1);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final data = await _cropKey.currentState?.crop();
      if (!mounted || data == null) return;
      Navigator.pop(
        context,
        ChatBackgroundDraft(bytes: data, blur: _blur, opacity: _opacity),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final l10n = context.l10n;
    final screen = MediaQuery.sizeOf(context);
    final aspect = screen.width / screen.height;
    return Dialog(
      backgroundColor: c.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.chatBackgroundEditorTitle,
                    style: serif(c, 20, weight: FontWeight.w500),
                  ),
                ),
                YxIconButton(
                  c: c,
                  icon: Icons.close_rounded,
                  onPressed: () => Navigator.pop(context),
                  tooltip: l10n.closeTooltip,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              flex: 3,
              child: _ResponsiveCropArea(
                cropKey: _cropKey,
                bytes: widget.bytes,
                aspect: aspect,
              ),
            ),
            Flexible(
              flex: 2,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text(
                      l10n.chatBackgroundCropHelp,
                      style: mono(c, 11, color: c.ink3),
                    ),
                    const SizedBox(height: 14),
                    _BackgroundSlider(
                      label: l10n.chatBackgroundBlurLabel,
                      valueLabel: '${_blur.round()} px',
                      value: _blur,
                      min: 0,
                      max: 24,
                      divisions: 24,
                      onChanged: (value) => setState(() => _blur = value),
                      c: c,
                    ),
                    _BackgroundSlider(
                      label: l10n.chatBubbleOpacityLabel,
                      valueLabel: '${(_opacity * 100).round()}%',
                      value: _opacity,
                      min: 0.35,
                      max: 1,
                      divisions: 13,
                      onChanged: (value) => setState(() => _opacity = value),
                      c: c,
                    ),
                    const SizedBox(height: 8),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => _cropKey.currentState?.reset(),
                          child: Text(l10n.resetAction),
                        ),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => Navigator.pop(context),
                          child: Text(l10n.cancelAction),
                        ),
                        FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 18),
                          label: Text(l10n.saveAction),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResponsiveCropArea extends StatelessWidget {
  const _ResponsiveCropArea({
    required this.cropKey,
    required this.bytes,
    required this.aspect,
  });
  final GlobalKey<ImageCropViewportState> cropKey;
  final Uint8List bytes;
  final double aspect;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.min(
        math.min(420.0, constraints.maxWidth),
        math.max(1.0, constraints.maxHeight - 48) * aspect,
      );
      return Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: ImageCropViewport(
            key: cropKey,
            bytes: bytes,
            aspectRatio: aspect,
          ),
        ),
      );
    },
  );
}

class _BackgroundSlider extends StatelessWidget {
  const _BackgroundSlider({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.c,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final YxPalette c;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(label, style: mono(c, 11, color: c.ink2)),
          const Spacer(),
          Text(valueLabel, style: mono(c, 11, color: c.ink3)),
        ],
      ),
      Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        activeColor: c.character,
        onChanged: onChanged,
      ),
    ],
  );
}

class _AvatarCropDialogState extends State<AvatarCropDialog> {
  final _cropKey = GlobalKey<ImageCropViewportState>();
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await _cropKey.currentState?.crop(maxDimension: 768);
      if (!mounted || bytes == null) return;
      Navigator.pop(context, bytes);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _resetView() {
    _cropKey.currentState?.reset();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Dialog(
      backgroundColor: c.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  context.l10n.avatarCropTitle,
                  style: serif(c, 20, weight: FontWeight.w500),
                ),
                const Spacer(),
                YxIconButton(
                  c: c,
                  icon: Icons.close_rounded,
                  onPressed: () => Navigator.pop(context),
                  tooltip: context.l10n.cancelAction,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              flex: 3,
              child: _ResponsiveCropArea(
                cropKey: _cropKey,
                bytes: widget.bytes,
                aspect: 1,
              ),
            ),
            Flexible(
              flex: 2,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.avatarCropHelp,
                      style: mono(c, 11, color: c.ink3),
                    ),
                    const SizedBox(height: 14),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: _resetView,
                          icon: const Icon(
                            Icons.center_focus_strong_rounded,
                            size: 18,
                          ),
                          label: Text(context.l10n.resetAction),
                        ),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => Navigator.pop(context),
                          child: Text(context.l10n.cancelAction),
                        ),
                        FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 18),
                          label: Text(context.l10n.saveAction),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
