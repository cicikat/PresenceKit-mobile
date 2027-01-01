import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/app_models.dart';
import 'chat_controller.dart';
import 'dream_library_controller.dart';

mixin DreamReveal on DreamLibraryController {
  final ScrollController scrollController = ScrollController();
  final List<ChatMessage> messages = [];

  String? sceneNotice;

  Future<void> appendDreamResponse(
    DreamChatResponse response,
    int generation,
  ) async {
    if (response.sceneCard != null && state != null) {
      state = state!.copyWith(sceneCard: response.sceneCard);
    }
    if (response.saved) {
      sceneNotice = 'saved';
    }
    if (response.error != null && response.error!.trim().isNotEmpty) {
      messages.add(
        ChatMessage(
          role: 'system',
          text: '（${response.error}）',
          time: dreamTimeLabel(),
        ),
      );
      return;
    }
    final hasReply =
        response.reply.trim().isNotEmpty || response.segments.isNotEmpty;
    if (!hasReply) return;
    final segments = response.segments.isNotEmpty
        ? [
            for (final segment in response.segments)
              NarrativeSegment(
                type: segment.type,
                text: dreamPlainText(segment.text),
              ),
          ]
        : dreamNarrative(response.reply);
    // Never hold the composer for a long sequence of timed paragraphs.
    if (segments.length > 6 ||
        segments.fold<int>(0, (n, s) => n + s.text.length) > 160) {
      messages.add(
        ChatMessage(
          role: 'him',
          text: response.reply,
          time: dreamTimeLabel(),
          segments: segments,
        ),
      );
      notifyListeners();
      scrollDreamToBottom();
      return;
    }
    for (final segment in segments) {
      for (final part in _splitReply(segment.text)) {
        if (!isLive(generation)) return;
        final done = Completer<void>();
        _revealDone = done;
        final revealed = ChatMessage(
          role: 'him',
          text: part,
          time: dreamTimeLabel(),
          animate: true,
          segments: [NarrativeSegment(type: segment.type, text: part)],
        );
        messages.add(revealed);
        _revealingId = revealed.id;
        notifyListeners();
        scrollDreamToBottom();
        final duration = Duration(
          milliseconds:
              (part.characters.length / ChatController.revealCps * 1000)
                  .round()
                  .clamp(1, 60000) +
              120,
        );
        final timer = Timer(duration, () {
          if (!done.isCompleted) done.complete();
        });
        final follow = Timer.periodic(const Duration(milliseconds: 100), (_) {
          if (disposed || !scrollController.hasClients) return;
          final position = scrollController.position;
          if (position.maxScrollExtent - position.pixels < 100) {
            scrollController.jumpTo(position.maxScrollExtent);
          }
        });
        await done.future;
        timer.cancel();
        follow.cancel();
        if (!isLive(generation)) return;
        markRevealStarted(revealed);
        if (identical(_revealDone, done)) _revealDone = null;
      }
    }
  }

  Completer<void>? _revealDone;
  int? _revealingId;

  void markRevealStarted(ChatMessage message) {
    final index = messages.indexWhere((m) => m.id == message.id);
    if (index >= 0) messages[index] = messages[index].settled();
  }

  void finishReveal([int? messageId]) {
    if (messageId != null && messageId != _revealingId) return;
    if (_revealDone?.isCompleted == false) _revealDone!.complete();
  }

  void scrollDreamToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (disposed || !scrollController.hasClients) return;
      if (scrollController.position.maxScrollExtent -
              scrollController.position.pixels >
          260) {
        return;
      }
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  String dreamTimeLabel() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  static List<String> _splitReply(String reply) => reply
      .split(RegExp(r'\n\s*\n'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();

  @override
  void dispose() {
    finishReveal();
    scrollController.dispose();
    super.dispose();
  }
}
