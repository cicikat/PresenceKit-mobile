import 'package:flutter/material.dart';

import '../../controllers/studio_controller.dart';
import '../../l10n/l10n.dart';
import '../../models/app_models.dart';
import '../../models/studio_models.dart';
import '../common_widgets.dart';
import 'studio_designed_space.dart';
import 'studio_item_card.dart';

class StudioSpaceDetailPage extends StatefulWidget {
  const StudioSpaceDetailPage({
    super.key,
    required this.c,
    required this.controller,
    required this.space,
  });

  final YxPalette c;
  final StudioController controller;
  final StudioSpace space;

  @override
  State<StudioSpaceDetailPage> createState() => _StudioSpaceDetailPageState();
}

class _StudioSpaceDetailPageState extends State<StudioSpaceDetailPage> {
  late Future<StudioSpace?> _spaceFuture;
  late final int _scope;
  bool _original = false;
  StudioItem? _reading;

  @override
  void initState() {
    super.initState();
    _scope = widget.controller.identityGeneration;
    _spaceFuture = widget.controller.loadSpace(widget.space.id);
  }

  void _reload() => setState(() {
    _reading = null;
    _spaceFuture = widget.controller.loadSpace(widget.space.id);
  });

  void _back() {
    if (_reading != null) {
      setState(() => _reading = null);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (_scope != widget.controller.identityGeneration) {
          return _frame(
            context,
            c: widget.c,
            title: '',
            body: Text(context.l10n.studioPreviewUnavailable),
            canReload: false,
          );
        }
        return FutureBuilder<StudioSpace?>(
          future: _spaceFuture,
          builder: (context, snapshot) {
            final l10n = context.l10n;
            final base = widget.c;
            final title = widget.space.title;
            if (snapshot.connectionState != ConnectionState.done) {
              return _frame(
                context,
                c: base,
                title: title,
                body: const CircularProgressIndicator(),
              );
            }
            if (snapshot.hasError) {
              return _frame(
                context,
                c: base,
                title: title,
                body: Text(
                  l10n.studioLoadFailed,
                  style: mono(base, 12, color: base.ink3),
                ),
              );
            }
            final space = snapshot.data;
            final view = space?.view;
            final item = _reading;
            final c = view == null || _original
                ? base
                : studioViewPalette(base, view);
            final Widget body;
            if (item != null) {
              body = ListView(
                key: ValueKey('studio-reader:${item.id}'),
                padding: const EdgeInsets.all(16),
                children: [
                  StudioItemCard(
                    c: c,
                    controller: widget.controller,
                    item: item,
                  ),
                ],
              );
            } else if (!_original && space != null && view != null) {
              body = StudioDesignedSpace(
                c: c,
                controller: widget.controller,
                space: space,
                view: view,
                onRead: (item) {
                  final referenced = StudioItemCard(
                    c: c,
                    controller: widget.controller,
                    item: item,
                  ).openReferencedContent(context);
                  if (referenced == null) setState(() => _reading = item);
                },
              );
            } else if (space == null || space.items.isEmpty) {
              body = Text(
                l10n.studioItemsEmpty,
                style: mono(c, 12, color: c.ink3),
              );
            } else {
              body = ListView.builder(
                key: const PageStorageKey('studio-original-space'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                itemCount: space.items.length,
                itemBuilder: (context, index) => StudioItemCard(
                  c: c,
                  controller: widget.controller,
                  item: space.items[index],
                ),
              );
            }
            return _frame(
              context,
              c: c,
              title: item?.title ?? title,
              body: body,
              canReload: item == null,
              switchLabel: view == null || item != null
                  ? null
                  : _original
                  ? l10n.studioDesignedView
                  : l10n.studioAllContent,
            );
          },
        );
      },
    );
  }

  Widget _frame(
    BuildContext context, {
    required YxPalette c,
    required String title,
    required Widget body,
    bool canReload = true,
    String? switchLabel,
  }) {
    final l10n = context.l10n;
    final reading =
        _reading != null && _scope == widget.controller.identityGeneration;
    return PopScope(
      canPop: !reading,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && reading) setState(() => _reading = null);
      },
      child: Scaffold(
        backgroundColor: c.surface,
        body: SafeArea(
          child: Column(
            children: [
              Container(
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.surfaceEdge)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: reading
                          ? _back
                          : () => Navigator.of(context).pop(),
                      tooltip: reading
                          ? MaterialLocalizations.of(context).backButtonTooltip
                          : l10n.studioBackToHub,
                      icon: Icon(Icons.arrow_back, size: 19, color: c.ink2),
                    ),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: serif(
                          c,
                          16,
                          color: c.ink1,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (canReload)
                      IconButton(
                        onPressed: _reload,
                        tooltip: l10n.retryAction,
                        icon: Icon(Icons.refresh, size: 19, color: c.ink2),
                      ),
                  ],
                ),
              ),
              if (switchLabel != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: c.ink1),
                      onPressed: () => setState(() => _original = !_original),
                      icon: Icon(
                        _original ? Icons.dashboard_outlined : Icons.list_alt,
                      ),
                      label: Text(switchLabel),
                    ),
                  ),
                ),
              Expanded(child: Center(child: body)),
            ],
          ),
        ),
      ),
    );
  }
}
