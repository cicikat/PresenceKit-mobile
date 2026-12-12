import 'chat_artifact.dart';
import 'studio_space_view.dart';

/// Studio / spaces data shapes (Phase 4.1 + desktop alignment), parsed from
/// `/spaces`, `/spaces/{id}`, `/studio/library`, and `/studio/self-item`.
/// Leaf model layer: no UI, controller, or service imports.
class StudioSpace {
  const StudioSpace({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.tag = '',
    this.layout = 'canvas',
    this.owner = '',
    this.revision = 1,
    this.itemCount = 0,
    this.items = const [],
    this.view,
  });

  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final String layout;
  final String owner;
  final int revision;
  final int itemCount;
  final List<StudioItem> items;
  final StudioSpaceView? view;

  static StudioSpace? fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    final layout = (json['layout'] ?? 'canvas').toString().trim();
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (item) => StudioItem.fromJson(
                  Map<String, dynamic>.from(item),
                  fallbackSpaceId: id,
                ),
              )
              .whereType<StudioItem>()
              .where((item) => item.spaceId == id)
              .toList(growable: false)
        : const <StudioItem>[];
    final count = json['item_count'] is num
        ? (json['item_count'] as num).toInt()
        : items.length;
    final revision = json['revision'];
    return StudioSpace(
      id: id,
      title: (json['title'] ?? json['name'] ?? id).toString(),
      subtitle: (json['subtitle'] ?? json['summary'] ?? '').toString(),
      tag: (json['tag'] ?? json['kind'] ?? layout).toString(),
      layout: layout.isEmpty ? 'canvas' : layout,
      owner: (json['owner'] ?? '').toString(),
      revision: revision is num ? revision.toInt() : 1,
      itemCount: count,
      items: items,
      view:
          revision is int &&
              items.map((item) => item.id).toSet().length == items.length
          ? StudioSpaceView.parse(json['view_v1'], {
              for (final item in items)
                if (item.spaceId == id) item.id,
            }, revision)
          : null,
    );
  }
}

class StudioChecklistEntry {
  const StudioChecklistEntry({required this.text, required this.done});

  final String text;
  final bool done;
}

class StudioTableData {
  const StudioTableData({required this.columns, required this.rows});

  final List<String> columns;
  final List<List<String>> rows;
}

class StudioSelfItemContent {
  const StudioSelfItemContent({
    required this.path,
    required this.content,
    this.truncated = false,
    this.nextOffset,
    this.size = 0,
    this.revision = 0,
  });

  final String path;
  final String content;
  final bool truncated;
  final int? nextOffset;
  final int size;
  final int revision;

  factory StudioSelfItemContent.fromJson(
    Map<String, dynamic> json,
  ) => StudioSelfItemContent(
    path: (json['path'] ?? '').toString(),
    content: (json['content'] ?? '').toString(),
    truncated: json['truncated'] == true,
    nextOffset: json['next_offset'] is int ? json['next_offset'] as int : null,
    size: json['size'] is num ? (json['size'] as num).toInt() : 0,
    revision: json['revision'] is num ? (json['revision'] as num).toInt() : 0,
  );
}

class StudioItem {
  const StudioItem({
    required this.id,
    required this.title,
    this.titleFromContent = false,
    this.kind = '',
    this.ref = '',
    this.spaceId = '',
    this.html = '',
    this.data = const {},
    this.revision = 1,
  });

  final String id;
  final String title;
  final bool titleFromContent;
  final String kind;
  final String ref;
  final String spaceId;

  /// Raw HTML payload for `html` items; rendered safely as read-only preview.
  final String html;
  final Map<String, dynamic> data;
  final int revision;

  String get noteText => (data['text'] ?? '').toString();

  String? get widgetKind {
    if (kind != 'widget') return null;
    final value = data['kind']?.toString();
    return (value == 'html_artifact' || value == 'structured') ? value : null;
  }

  String? get widgetArtifactId {
    if (widgetKind != 'html_artifact') return null;
    final value = data['artifact_id']?.toString().trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  ChatArtifact? toArtifact() {
    if (kind == 'artifact_ref') {
      final artifactId = ref.trim();
      if (!ChatArtifact.idPattern.hasMatch(artifactId)) return null;
      return ChatArtifact(
        id: artifactId,
        filename:
            data['filename']?.toString() ??
            (title.isNotEmpty ? title : artifactId),
        previewV1: data['preview_v1'],
        mime: (data['mime'] ?? 'application/octet-stream').toString(),
        size: data['size'] is num ? (data['size'] as num).toInt() : 0,
        previewable: data['previewable'] == true,
        kind: data['kind']?.toString() == 'image' ? 'image' : null,
      );
    }
    final artifactId = widgetArtifactId;
    if (artifactId != null && ChatArtifact.idPattern.hasMatch(artifactId)) {
      return ChatArtifact(
        id: artifactId,
        filename: title.isNotEmpty ? title : '$artifactId.html',
        mime: 'text/html',
        size: 0,
        previewable: true,
      );
    }
    return null;
  }

  List<StudioChecklistEntry>? asChecklist() {
    if (kind != 'widget' || widgetKind != 'structured') return null;
    final value = data['value'];
    if (value is! List || value.isEmpty) return null;
    final entries = <StudioChecklistEntry>[];
    for (final entry in value) {
      if (entry is! Map) return null;
      final text = entry['text'];
      if (text is! String) return null;
      entries.add(
        StudioChecklistEntry(text: text, done: entry['done'] == true),
      );
    }
    return entries;
  }

  StudioTableData? asTable() {
    if (kind != 'widget' || widgetKind != 'structured') return null;
    final value = data['value'];
    if (value is Map) {
      final columns = value['columns'];
      final rows = value['rows'];
      if (columns is List &&
          rows is List &&
          columns.every((col) => col is String)) {
        return StudioTableData(
          columns: columns.cast<String>(),
          rows: rows
              .map(
                (row) => row is List
                    ? row
                          .map((cell) => cell == null ? '' : cell.toString())
                          .toList(growable: false)
                    : <String>[row == null ? '' : row.toString()],
              )
              .toList(growable: false),
        );
      }
      return null;
    }
    if (value is List && value.isNotEmpty && value.every((row) => row is Map)) {
      final records = value.cast<Map>();
      final columns = <String>[];
      for (final rec in records) {
        for (final key in rec.keys) {
          final col = key.toString();
          if (!columns.contains(col)) columns.add(col);
        }
      }
      if (columns.isEmpty) return null;
      return StudioTableData(
        columns: columns,
        rows: records
            .map(
              (rec) => columns
                  .map((col) => rec[col] == null ? '' : rec[col].toString())
                  .toList(growable: false),
            )
            .toList(growable: false),
      );
    }
    return null;
  }

  static String _fallbackTitle({
    required String explicitTitle,
    required String kind,
    required String ref,
    required Map<String, dynamic> data,
  }) {
    if (explicitTitle.isNotEmpty) return explicitTitle;
    if (kind == 'note') {
      final text = (data['text'] ?? '').toString();
      for (final line in text.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isNotEmpty) {
          return trimmed.length > 40 ? trimmed.substring(0, 40) : trimmed;
        }
      }
      return '';
    }
    if (kind == 'self_ref' || kind == 'artifact_ref' || kind == 'file') {
      if (ref.isEmpty) return '';
      final parts = ref.split('/');
      return parts.last.isNotEmpty ? parts.last : ref;
    }
    if (kind == 'diary_ref') return ref;
    if (kind == 'widget' && data['kind'] == 'html_artifact') {
      return (data['artifact_id'] ?? '').toString();
    }
    return '';
  }

  static StudioItem? fromJson(
    Map<String, dynamic> json, {
    String fallbackSpaceId = '',
  }) {
    final id = (json['id'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    final kind = (json['kind'] ?? json['type'] ?? '').toString().trim();
    final ref = (json['ref'] ?? '').toString().trim();
    final rawData = json['data'];
    final data = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : const <String, dynamic>{};
    final explicitTitle = (json['title'] ?? json['name'] ?? '')
        .toString()
        .trim();
    final title = _fallbackTitle(
      explicitTitle: explicitTitle,
      kind: kind,
      ref: ref,
      data: data,
    );
    return StudioItem(
      id: id,
      title: title,
      titleFromContent: explicitTitle.isEmpty && kind == 'note',
      kind: kind,
      ref: ref,
      spaceId: (json['space_id'] ?? json['spaceId'] ?? fallbackSpaceId)
          .toString(),
      html: (json['html'] ?? json['content_html'] ?? '').toString(),
      data: data,
      revision: json['revision'] is num ? (json['revision'] as num).toInt() : 1,
    );
  }

  static List<StudioItem> fromLibraryJson(Map<String, dynamic> json) {
    final items = <StudioItem>[];
    final artifacts = json['artifacts'];
    if (artifacts is List) {
      for (final raw in artifacts.whereType<Map>()) {
        final map = Map<String, dynamic>.from(raw);
        final id = (map['id'] ?? '').toString().trim();
        if (id.isEmpty) continue;
        final filename = (map['filename'] ?? id).toString();
        items.add(
          StudioItem(
            id: id,
            title: filename,
            kind: 'artifact_ref',
            ref: id,
            data: {
              'preview_v1': map['preview_v1'],
              'filename': filename,
              'mime': (map['mime'] ?? 'application/octet-stream').toString(),
              'size': map['size'] is num ? (map['size'] as num).toInt() : 0,
              'previewable': map['previewable'] == true,
              if (map['kind'] != null) 'kind': map['kind'].toString(),
            },
            revision: map['revision'] is num
                ? (map['revision'] as num).toInt()
                : 1,
          ),
        );
      }
    }
    final selfItems = json['self_items'];
    if (selfItems is List) {
      for (final raw in selfItems.whereType<Map>()) {
        final map = Map<String, dynamic>.from(raw);
        final path = (map['path'] ?? '').toString().trim();
        if (path.isEmpty) continue;
        final base = path.split('/').last;
        items.add(
          StudioItem(
            id: 'self:$path',
            title: base.isNotEmpty ? base : path,
            kind: 'self_ref',
            ref: path,
            data: {
              'self_kind': (map['kind'] ?? 'file').toString(),
              'size': map['size'] is num ? (map['size'] as num).toInt() : 0,
              'previewable': map['previewable'] == true,
            },
          ),
        );
      }
    }
    if (items.isEmpty) {
      final legacy = json['items'] ?? json['library'];
      if (legacy is List) {
        items.addAll(
          legacy
              .whereType<Map>()
              .map(
                (item) => StudioItem.fromJson(Map<String, dynamic>.from(item)),
              )
              .whereType<StudioItem>(),
        );
      }
    }
    return items;
  }
}
