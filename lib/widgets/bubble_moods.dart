import '../l10n/l10n.dart';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../controllers/chat_controller.dart';
import '../models/app_models.dart';
import '../models/session_scope.dart';

class MoodTimeline extends StatefulWidget {
  const MoodTimeline({
    super.key,
    required this.controller,
    required this.turns,
    required this.revision,
    required this.builder,
  });
  final List<String> turns;
  final int revision;
  final ChatController controller;
  final Widget Function(BuildContext, MoodTimelineState) builder;
  @override
  MoodTimelineState createState() => MoodTimelineState();
}

class MoodTimelineState extends State<MoodTimeline> {
  int generation = 0;
  List<Map> rows = [];
  List<String> palette = [];
  VoiceInputScope? stamp;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void didUpdateWidget(MoodTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final scope = widget.controller.runtime.voiceScope?.call();
    if (oldWidget.controller != widget.controller ||
        oldWidget.revision != widget.revision ||
        !listEquals(oldWidget.turns, widget.turns) ||
        (scope != null && !scope.matches(stamp))) {
      refresh();
    }
  }

  Future<Map> request(Map<String, dynamic> body, VoiceInputScope scope) async {
    final runtime = widget.controller.runtime;
    final token = runtime.accessToken;
    bool current() =>
        mounted &&
        !runtime.session.disposed &&
        token == runtime.accessToken &&
        scope.matches(runtime.voiceScope?.call()) &&
        scope.grant.domain == 'reality' &&
        runtime.deliveryCharId() == scope.grant.charId &&
        runtime.deliveryOwner() == scope.grant.ownerId;
    if (token == null || !current()) throw StateError('session');
    final value = await runtime.backend().bubbleMoods(
      token: token,
      sessionId: scope.grant.sessionId,
      stillCurrent: current,
      body: body,
    );
    if (!current()) throw StateError('session');
    return value;
  }

  Future<void> refresh() async {
    final id = ++generation;
    final scope = widget.controller.runtime.voiceScope?.call();
    if (scope == null || !scope.matches(stamp)) rows = [];
    stamp = scope;
    if (scope == null || widget.turns.isEmpty) return;
    final turns = widget.turns;
    final result = <Map>[];
    try {
      for (int i = 0; i < turns.length; i += 64) {
        final data = await request({
          'turns': turns.skip(i).take(64).toList(),
        }, scope);
        if (id != generation || !mounted) return;
        result.addAll((data['rows'] as List).cast<Map>());
        palette = (data['palette'] as List).cast<String>();
      }
      setState(() => rows = result);
    } catch (_) {
      if (mounted && id == generation) setState(() => rows = []);
    }
  }

  Future<void> pick(BuildContext target, Map row, VoiceInputScope scope) async {
    final box = target.findRenderObject() as RenderBox;
    final screen = Overlay.of(target).context.findRenderObject() as RenderBox;
    final rect = box.localToGlobal(Offset.zero, ancestor: screen) & box.size;
    bool more = false;
    final face = await showMenu<String>(
      context: target,
      semanticLabel: context.l10n.moodPick,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      position: RelativeRect.fromRect(rect, Offset.zero & screen.size),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: StatefulBuilder(
            builder: (ctx, update) => Wrap(
              children: [
                for (final item in palette.take(more ? palette.length : 6))
                  IconButton(
                    tooltip: row['emoji'] == item
                        ? '${context.l10n.moodRemove} $item'
                        : item,
                    isSelected: row['emoji'] == item,
                    onPressed: () => Navigator.pop(ctx, item),
                    icon: Text(item, style: const TextStyle(fontSize: 21)),
                  ),
                if (!more)
                  IconButton(
                    tooltip: context.l10n.moodMore,
                    icon: const Icon(Icons.add),
                    onPressed: () => update(() => more = true),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    if (!mounted || face == null) return;
    try {
      await request({
        'turn': row['turn'],
        'anchor': row['anchor'],
        'version': row['version'],
        'op':
            'mobile-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
        'emoji': face == row['emoji'] ? '' : face,
      }, scope);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.moodRetry)));
      }
    }
    if (mounted) await refresh();
  }

  Widget wrap(ChatMessage m, List<ChatMessage> timeline, Widget child) {
    final scope = stamp;
    if (m.turnId == null ||
        scope == null ||
        !scope.matches(widget.controller.runtime.voiceScope?.call())) {
      return child;
    }
    final mine = m.role == 'you';
    final group = timeline
        .where(
          (v) =>
              v.turnId == m.turnId &&
              v.role == m.role &&
              v.text.trim().isNotEmpty,
        )
        .toList();
    final parts = rows
        .where(
          (r) =>
              r['turn'] == m.turnId &&
              r['side'] == (mine ? 'user' : 'assistant'),
        )
        .toList();
    if (parts.isEmpty || group.length != parts.length) return child;
    for (int i = 0; i < parts.length; i++) {
      if (parts[i]['index'] != i || group[i].text.trim() != parts[i]['text']) {
        return child;
      }
    }
    final index = group.indexWhere((v) => v.id == m.id);
    if (index < 0) return child;
    final row = parts[index];
    final emoji = row['emoji'] as String;
    return Builder(
      key: ValueKey(m.id),
      builder: (target) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!mine && m.sticker == null)
            GestureDetector(
              onDoubleTap: () => pick(target, row, scope),
              child: child,
            )
          else
            child,
          if (emoji.isNotEmpty)
            Align(
              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: ActionChip(
                  label: Text(emoji),
                  tooltip: mine
                      ? context.l10n.moodCharacter
                      : context.l10n.moodMine,
                  onPressed: () => mine
                      ? ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${context.l10n.moodCharacter} $emoji',
                            ),
                          ),
                        )
                      : pick(target, row, scope),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, this);
}
