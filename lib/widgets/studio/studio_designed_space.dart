import 'package:flutter/material.dart';

import '../../controllers/studio_controller.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../models/studio_models.dart';
import '../../models/studio_space_view.dart';
import 'studio_item_card.dart';

YxPalette studioViewPalette(YxPalette base, StudioSpaceView view) {
  final (bg, ink, tint) = switch (view.theme) {
    StudioViewTheme.paper => (0xfff8f1e4, 0xff372718, 0xff955f30),
    StudioViewTheme.night => (0xff161d2d, 0xffe9edf8, 0xffa5baf4),
    StudioViewTheme.forest => (0xffedf3e8, 0xff223b2c, 0xff447e52),
    StudioViewTheme.rose => (0xfff9eef1, 0xff542d3b, 0xffa34d70),
  };
  final surface = Color(view.background ?? bg);
  final requestedInk = Color(view.foreground ?? ink);
  final accent = Color(view.accent ?? tint);
  double contrast(Color other) {
    final a = surface.computeLuminance();
    final b = other.computeLuminance();
    return a >= b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
  }

  final neutral = contrast(Colors.black) >= contrast(Colors.white)
      ? Colors.black
      : Colors.white;
  final readable = contrast(requestedInk) >= 4.5 ? requestedInk : neutral;
  final readableAccent = contrast(accent) >= 4.5 ? accent : readable;
  return base.copyWith(
    surface: surface,
    surfaceDeep: Color.lerp(surface, readable, .035),
    surfaceSoft: Color.lerp(surface, readable, .06),
    surfaceEdge: Color.lerp(surface, readable, .18),
    ink1: readable,
    ink2: readable,
    ink3: readable,
    character: readableAccent,
    characterSoft: Color.lerp(surface, accent, .1),
  );
}

class StudioDesignedSpace extends StatelessWidget {
  const StudioDesignedSpace({
    super.key,
    required this.c,
    required this.controller,
    required this.space,
    required this.view,
    required this.onRead,
  });

  final YxPalette c;
  final StudioController controller;
  final StudioSpace space;
  final StudioSpaceView view;
  final ValueChanged<StudioItem> onRead;

  @override
  Widget build(BuildContext context) {
    final items = {
      for (final item in space.items)
        if (item.spaceId == space.id) item.id: item,
    };
    return ListView(
      key: const PageStorageKey('studio-designed-space'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.characterSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            view.title,
            style: TextStyle(
              color: c.ink1,
              fontSize: 25,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (final section in view.sections) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 22, 2, 9),
            child: Semantics(
              header: true,
              child: Text(
                section.title,
                style: TextStyle(
                  color: c.ink1,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          for (final entry in section.items)
            if (items[entry.id] case final StudioItem item)
              entry.preview == StudioViewPreview.full
                  ? StudioItemCard(c: c, controller: controller, item: item)
                  : _summary(context, item, entry.preview),
        ],
      ],
    );
  }

  Widget _summary(
    BuildContext context,
    StudioItem item,
    StudioViewPreview preview,
  ) {
    final titleOnly = preview == StudioViewPreview.title;
    final label = item.title.isEmpty || (titleOnly && item.titleFromContent)
        ? context.l10n.studioOpenContent
        : item.title;
    final excerpt = !titleOnly && item.kind == 'note'
        ? item.noteText.trim()
        : '';
    final abbreviated = excerpt.length > 450
        ? '${String.fromCharCodes(excerpt.runes.take(180))}…'
        : excerpt;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: c.surfaceDeep,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.surfaceEdge),
      ),
      child: ListTile(
        key: ValueKey('studio-view-item:${item.id}'),
        leading: Icon(
          titleOnly ? Icons.mail_outline : Icons.notes_outlined,
          color: c.character,
        ),
        title: Text(label, style: TextStyle(color: c.ink1)),
        subtitle: abbreviated.isEmpty
            ? null
            : Text(
                abbreviated,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.ink2),
              ),
        trailing: Icon(Icons.chevron_right, color: c.ink2),
        onTap: () => onRead(item),
      ),
    );
  }
}
