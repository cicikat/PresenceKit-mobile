import 'package:flutter/material.dart';

import '../../controllers/chat_draft_controller.dart';

/// Binds a disposable input widget to a conversation-owned draft. Text changes
/// from an older accepted send also update a newly mounted composer.
abstract class DraftComposerState<W extends StatefulWidget> extends State<W> {
  ChatDraft? get providedDraft;
  late ChatDraft editor;
  ChatDraft? _provided;
  final draftText = ValueNotifier<String>('');

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _provided = providedDraft;
    editor = _provided ?? ChatDraft();
    // A composition belongs to the previous input connection; keep the text
    // and selection without restoring an abandoned IME composition.
    editor.clearComposing();
    draftText.value = editor.text;
    editor.addListener(_changed);
  }

  void _changed() => draftText.value = editor.text;

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_provided, providedDraft)) {
      editor.removeListener(_changed);
      if (_provided == null) editor.dispose();
      _bind();
    }
  }

  Future<void> submitDraft(Future<bool> Function(String) send) async {
    final original = editor;
    final text = original.text;
    if (text.trim().isEmpty) return;
    // A second tap sees an empty draft immediately. Typing another message
    // does not have to wait for the previous disk write.
    final previous = original.value;
    original.clear();
    final cleared = original.revision;
    var saved = false;
    try {
      saved = await send(text);
    } finally {
      if (!saved && !original.closed && original.revision == cleared) {
        original.value = previous.copyWith(composing: TextRange.empty);
      }
    }
  }

  @override
  void dispose() {
    editor.removeListener(_changed);
    if (_provided == null) editor.dispose();
    draftText.dispose();
    super.dispose();
  }
}
