import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';

/// One unsent input, separate from the durable outgoing queue.
class ChatDraft extends TextEditingController {
  int revision = 0;
  bool closed = false;

  @override
  set value(TextEditingValue next) {
    if (closed) return;
    if (next.text != super.value.text) revision++;
    super.value = next;
  }

  void accept(int sentRevision) {
    if (!closed && revision == sentRevision) clear();
  }

  @override
  void dispose() {
    closed = true;
    super.dispose();
  }
}

/// Session-lifetime drafts. A transport grant renewal does not start a new
/// logical conversation. Credentials are never retained as map keys or logged.
class ChatDraftController {
  final _drafts = <(String, String, String, String, String), ChatDraft>{};

  ChatDraft select({
    required String? origin,
    required String? owner,
    required String? character,
    required String? credential,
    String realm = 'reality',
  }) {
    final key = (
      origin?.trim() ?? '',
      owner?.trim() ?? '',
      character?.trim() ?? '',
      sha256.convert(utf8.encode(credential?.trim() ?? '')).toString(),
      realm,
    );
    return _drafts.putIfAbsent(key, ChatDraft.new);
  }

  void dispose() {
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    _drafts.clear();
  }
}
