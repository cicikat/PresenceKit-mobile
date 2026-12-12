enum StudioViewTheme { paper, night, forest, rose }

enum StudioViewPreview { title, excerpt, full }

typedef StudioViewItem = ({String id, StudioViewPreview preview, int span});
typedef StudioViewSection = ({String title, List<StudioViewItem> items});

class StudioSpaceView {
  const StudioSpaceView._({
    required this.revision,
    required this.title,
    required this.theme,
    required this.columns,
    required this.sections,
    this.accent,
    this.background,
    this.foreground,
  });

  final int revision;
  final String title;
  final StudioViewTheme theme;
  final int columns;
  final List<StudioViewSection> sections;
  final int? accent;
  final int? background;
  final int? foreground;

  static final _hex = RegExp(r'^#[0-9a-fA-F]{6}$');
  static final _id = RegExp(r'^[a-zA-Z0-9_-]{1,80}$');
  static final _nonTitle = RegExp(
    r'[<>\u0000-\u001f\u007f-\u009f\u2028\u2029]',
  );

  static bool _validTitle(String value) =>
      value.trim().isNotEmpty &&
      value.trim() == value &&
      value.runes.length <= 80 &&
      !_nonTitle.hasMatch(value);

  static int? _color(Object? raw) => raw is String && _hex.hasMatch(raw)
      ? 0xff000000 | int.parse(raw.substring(1), radix: 16)
      : null;

  static StudioSpaceView? parse(
    Object? raw,
    Set<String> visibleIds,
    int spaceRevision,
  ) {
    if (raw is! Map ||
        raw.keys.any(
          (key) => !const {
            'version',
            'revision',
            'title',
            'theme',
            'columns',
            'sections',
            'accent',
            'background',
            'foreground',
          }.contains(key),
        ) ||
        raw['version'] is! int ||
        raw['version'] != 1) {
      return null;
    }
    final revision = raw['revision'];
    final title = raw['title'];
    final theme = StudioViewTheme.values.asNameMap()[raw['theme']];
    final columns = raw['columns'];
    final sections = raw['sections'];
    if (revision is! int ||
        revision < 1 ||
        revision > spaceRevision ||
        title is! String ||
        !_validTitle(title) ||
        theme == null ||
        columns is! int ||
        columns < 1 ||
        columns > 3 ||
        sections is! List ||
        sections.isEmpty ||
        sections.length > 12) {
      return null;
    }
    final accent = _color(raw['accent']);
    final background = _color(raw['background']);
    final foreground = _color(raw['foreground']);
    if ((raw.containsKey('accent') && accent == null) ||
        (raw.containsKey('foreground') && foreground == null) ||
        (raw.containsKey('background') && background == null) ||
        (background == null) != (foreground == null)) {
      return null;
    }

    final seen = <String>{};
    final parsed = <StudioViewSection>[];
    for (final section in sections) {
      if (section is! Map ||
          section.keys.any((key) => key != 'title' && key != 'items')) {
        return null;
      }
      final heading = section['title'];
      final rows = section['items'];
      if (heading is! String ||
          !_validTitle(heading) ||
          rows is! List ||
          rows.isEmpty ||
          rows.length + seen.length > 60) {
        return null;
      }
      final items = <StudioViewItem>[];
      for (final row in rows) {
        if (row is! Map ||
            row.keys.any(
              (key) => key != 'item_id' && key != 'preview' && key != 'span',
            )) {
          return null;
        }
        final id = row['item_id'];
        final preview = StudioViewPreview.values.asNameMap()[row['preview']];
        final span = row['span'];
        if (id is! String ||
            !_id.hasMatch(id) ||
            !visibleIds.contains(id) ||
            !seen.add(id) ||
            preview == null ||
            span is! int ||
            span < 1 ||
            span > columns) {
          return null;
        }
        items.add((id: id, preview: preview, span: span));
      }
      parsed.add((title: heading, items: List.unmodifiable(items)));
    }
    return StudioSpaceView._(
      revision: revision,
      title: title,
      theme: theme,
      columns: columns,
      sections: List.unmodifiable(parsed),
      accent: accent,
      background: background,
      foreground: foreground,
    );
  }
}
