import 'package:flutter/material.dart';
import '../controllers/dream_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import 'common_widgets.dart';

Future<void> showDreamBook(
  BuildContext context,
  DreamController controller,
  YxPalette c,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: c.surface,
  builder: (_) => FractionallySizedBox(
    heightFactor: .9,
    child: _DreamBook(controller: controller, c: c),
  ),
);

class _DreamBook extends StatefulWidget {
  const _DreamBook({required this.controller, required this.c});
  final DreamController controller;
  final YxPalette c;

  @override
  State<_DreamBook> createState() => _DreamBookState();
}

class _DreamBookState extends State<_DreamBook> {
  late final int _generation = widget.controller.bookGeneration;
  final _items = <Map<String, dynamic>>[];
  final _lines = <Map<String, dynamic>>[];
  Map<String, dynamic>? _selected;
  bool _busy = false, _failed = false, _more = false, _partial = false;
  int _request = 0, _offset = 0;
  final _pages = PageStorageBucket();

  bool get _current =>
      mounted && widget.controller.bookGeneration == _generation;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_checkScope);
    _load();
  }

  void _checkScope() {
    if (!_current && mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_checkScope);
    super.dispose();
  }

  Future<void> _load({Map<String, dynamic>? story}) async {
    if (!_current || _busy) return;
    final request = ++_request;
    setState(() {
      _busy = true;
      _failed = false;
      _selected = story;
    });
    try {
      final response = await widget.controller.readBook(
        dreamId: story?['dream_id'] as String?,
        offset: _offset,
      );
      if (!_current || request != _request) return;
      final raw = response[story == null ? 'items' : 'messages'] as List;
      if (story == null) {
        final seen = _items.map((row) => row['dream_id']).toSet();
        final page = <Map<String, dynamic>>[];
        for (final row in raw.whereType<Map<String, dynamic>>()) {
          if (row['char_id'] != response['char_id']) {
            throw const FormatException('Character changed');
          }
          final id = row['dream_id'];
          if (id is String && id.isNotEmpty && seen.add(id)) page.add(row);
        }
        _items.addAll(page);
        _offset += raw.length;
        _more =
            raw.isNotEmpty && _offset <= 10000 && response['has_more'] == true;
      } else {
        _partial = response['partial_read'] == true;
        _lines.clear();
        for (final row in raw.whereType<Map<String, dynamic>>()) {
          if (row['content'] is! String ||
              (row['content'] as String).trim().isEmpty) {
            continue;
          }
          if (row['role'] == 'assistant' ||
              row['role'] == 'user' ||
              (story['dream_mode'] == 'rpg' &&
                  const ['character', 'kp', 'shared'].contains(row['lane']))) {
            _lines.add(row);
          }
        }
      }
    } catch (_) {
      if (_current && request == _request) _failed = true;
    } finally {
      if (_current && request == _request) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _back() {
    if (_selected == null || !_current) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      ++_request;
      _busy = false;
      _failed = false;
      _selected = null;
      _lines.clear();
      _partial = false;
    });
  }

  String _title(Map<String, dynamic> story) {
    final title = story['summary_title']?.toString().trim() ?? '';
    final world = story['world_name']?.toString().trim() ?? '';
    if (title.isNotEmpty) return title;
    return world.isNotEmpty && world != 'unknown' && !world.startsWith('_')
        ? world
        : context.l10n.dreamStory;
  }

  String _date(Map<String, dynamic> story) {
    final stamp = story['started_at'] ?? story['ended_at'];
    if (stamp is! num ||
        !stamp.isFinite ||
        stamp <= 0 ||
        stamp > 8640000000000000) {
      return '';
    }
    final time = DateTime.fromMillisecondsSinceEpoch(
      (stamp < 10000000000 ? stamp * 1000 : stamp).round(),
    );
    return MaterialLocalizations.of(context).formatMediumDate(time);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = widget.c;
    final story = _selected;
    if (!_current) {
      return Center(
        child: TextButton(onPressed: _back, child: Text(l.closeAction)),
      );
    }
    return PopScope(
      canPop: story == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: IconButton(
                tooltip: story == null ? l.closeAction : l.dreamReturn,
                icon: Icon(
                  story == null ? Icons.close : Icons.chevron_left,
                  color: c.ink1,
                ),
                onPressed: _back,
              ),
              title: Text(
                story == null ? l.dreamBook : _title(story),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: serif(c, 20),
              ),
            ),
            if (_partial) Text(l.dreamBookPartial, style: serif(c, 14)),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (_failed)
              TextButton.icon(
                onPressed: () => _load(story: story),
                icon: const Icon(Icons.refresh),
                label: Text('${l.dreamBookFailed} · ${l.retryAction}'),
              ),
            if (!_busy && !_failed && (story == null ? _items : _lines).isEmpty)
              Expanded(
                child: Center(
                  child: Text(l.dreamBookEmpty, style: serif(c, 16)),
                ),
              )
            else
              Expanded(
                child: PageStorage(
                  bucket: _pages,
                  child: ListView.builder(
                    key: PageStorageKey<String>(
                      story == null ? 'book' : 'story-${story["dream_id"]}',
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                    itemCount: story == null
                        ? _items.length + (_more && !_failed ? 1 : 0)
                        : _lines.length,
                    itemBuilder: (context, index) {
                      if (story != null) {
                        final row = _lines[index];
                        final me =
                            row['role'] == 'user' ||
                            row['kind'] == 'user_action';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: me
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            children: [
                              Text(
                                me
                                    ? l.dreamBookMe
                                    : switch (row['lane']) {
                                        'kp' => l.dreamRpgLaneHost,
                                        'shared' => l.dreamRpgLaneShared,
                                        'character' => l.dreamRpgLaneCharacter,
                                        _ => l.dreamBookOther,
                                      },
                                style: serif(c, 13, color: c.ink3),
                              ),
                              const SizedBox(height: 5),
                              SelectableText(
                                me
                                    ? row['content'] as String
                                    : dreamReadingText(
                                        row['content'] as String,
                                      ),
                                style: serif(c, 16).copyWith(height: 1.8),
                              ),
                            ],
                          ),
                        );
                      }
                      if (index == _items.length) {
                        return TextButton(
                          onPressed: _busy ? null : () => _load(),
                          child: Text(l.dreamBookMore),
                        );
                      }
                      final item = _items[index];
                      final summary =
                          item['summary_preview']?.toString().trim() ?? '';
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        onTap: _busy ? null : () => _load(story: item),
                        title: Text(_title(item), style: serif(c, 18)),
                        subtitle: Text(
                          [
                            _date(item),
                            summary,
                          ].where((v) => v.isNotEmpty).join('  ·  '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: serif(c, 14, color: c.ink2),
                        ),
                        trailing: Icon(Icons.chevron_right, color: c.ink3),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
