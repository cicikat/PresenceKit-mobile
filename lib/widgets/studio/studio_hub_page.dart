import 'package:flutter/material.dart';

import '../../controllers/studio_controller.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../models/studio_models.dart';
import '../common_widgets.dart';
import 'studio_item_card.dart';
import 'studio_space_detail_page.dart';

/// Muse studio hub (Phase 4.1): segmented Spaces/Library switch, search,
/// and a 2-column space grid — no horizontal capsule strip.
/// Data comes only from [StudioController]; unavailable backend endpoints
/// render the honest empty state.
class StudioHubPage extends StatefulWidget {
  const StudioHubPage({super.key, required this.c, required this.controller});

  final YxPalette c;
  final StudioController controller;

  @override
  State<StudioHubPage> createState() => _StudioHubPageState();
}

class _StudioHubPageState extends State<StudioHubPage> {
  bool _showLibrary = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = widget.c;
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: BorderSide(color: c.surfaceEdge)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.studioTitle,
                      style: serif(
                        c,
                        17,
                        color: c.ink1,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: controller.loading ? null : controller.load,
                    tooltip: l10n.retryAction,
                    icon: Icon(Icons.refresh, size: 19, color: c.ink2),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _segment(
                      label:
                          '${l10n.studioAllSpaces} (${controller.spaces?.length ?? 0})',
                      selected: !_showLibrary,
                      onTap: () => setState(() => _showLibrary = false),
                    ),
                    _segment(
                      label:
                          '${l10n.studioAllItems} (${controller.library?.length ?? 0})',
                      selected: _showLibrary,
                      onTap: () => setState(() => _showLibrary = true),
                    ),
                  ],
                ),
              ),
            ),
            if (!_showLibrary)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  onChanged: controller.setQuery,
                  decoration: InputDecoration(
                    hintText: l10n.studioSearchHint,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            Expanded(child: _body(context)),
          ],
        );
      },
    );
  }

  Widget _segment({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final c = widget.c;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.characterSoft : c.surfaceSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? c.character : c.surfaceEdge),
        ),
        child: Text(
          label,
          style: mono(
            c,
            11,
            color: selected ? c.character : c.ink2,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    final c = widget.c;
    final controller = widget.controller;
    if (controller.loading && controller.spaces == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.error != null &&
        controller.spaces == null &&
        controller.library == null) {
      return _errorState(l10n.studioLoadFailed, controller.load);
    }
    if (_showLibrary) {
      final items = controller.library;
      if (items == null || items.isEmpty) {
        return _empty(l10n.studioItemsEmpty);
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          for (final item in items)
            StudioItemCard(c: c, controller: controller, item: item),
        ],
      );
    }
    final spaces = controller.visibleSpaces;
    if (controller.spaces == null || spaces.isEmpty) {
      return _empty(l10n.studioEmpty);
    }
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.15,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [for (final space in spaces) _tile(context, space)],
    );
  }

  Widget _tile(BuildContext context, StudioSpace space) {
    final c = widget.c;
    final l10n = context.l10n;
    final subtitle = space.subtitle.trim().isNotEmpty
        ? space.subtitle.trim()
        : l10n.studioItemCount(space.itemCount);
    return InkWell(
      onTap: () {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => StudioSpaceDetailPage(
              c: c,
              controller: widget.controller,
              space: space,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: _cardDecoration(c),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c.characterSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.auto_awesome_mosaic_outlined,
                    size: 17,
                    color: c.character,
                  ),
                ),
                const Spacer(),
                if (space.tag.isNotEmpty)
                  Text(space.tag, style: mono(c, 9.5, color: c.ink3)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              space.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: serif(c, 14.5, color: c.ink1, weight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: mono(c, 10, color: c.ink3),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(String text) {
    final c = widget.c;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: mono(c, 12, color: c.ink3),
        ),
      ),
    );
  }

  Widget _errorState(String text, VoidCallback onRetry) {
    final c = widget.c;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: mono(c, 12, color: c.ink3),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(context.l10n.retryAction),
            ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration(YxPalette c) => BoxDecoration(
    color: c.surfaceDeep,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: c.surfaceEdge),
  );
}
