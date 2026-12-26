import 'package:flutter/material.dart';

import '../controllers/connection_controller.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart' show YxPalette;
import 'settings_module.dart';

class ModelRoutingSettings extends StatelessWidget {
  const ModelRoutingSettings({
    super.key,
    required this.c,
    required this.connection,
  });
  final YxPalette c;
  final ConnectionController connection;

  @override
  Widget build(BuildContext context) => SettingsModule(
    c: c,
    title: context.l10n.modelRoutingTitle,
    icon: Icons.route_outlined,
    children: [
      _ProfilePicker(
        key: ValueKey((
          connection.backend,
          connection.baseUrl,
          connection.token.hashCode,
        )),
        connection: connection,
      ),
    ],
  );
}

class _ProfilePicker extends StatefulWidget {
  const _ProfilePicker({super.key, required this.connection});
  final ConnectionController connection;

  @override
  State<_ProfilePicker> createState() => _ProfilePickerState();
}

class _ProfilePickerState extends State<_ProfilePicker> {
  final Map<String, String> profiles = {};
  String? active;
  bool busy = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    sync();
  }

  Future<void> sync() async {
    if (busy) return;
    final connection = widget.connection;
    final backend = connection.backend;
    final token = connection.token;
    final origin = connection.baseUrl;
    bool current() =>
        mounted &&
        connection.token == token &&
        connection.baseUrl == origin &&
        identical(connection.backend, backend);
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await backend.modelRouting(
        token: token,
        canDispatch: current,
      );
      if (!current()) return;
      profiles.clear();
      for (final row in (result['profiles'] as List? ?? const [])) {
        if (row is! Map) continue;
        final id = row['name']?.toString() ?? '';
        if (id.isEmpty) continue;
        final model = row['model']?.toString();
        final label = (model ?? '').isEmpty
            ? row['chat_preset']?.toString()
            : model;
        profiles[id] = (label == null || label.isEmpty) ? id : '$id · $label';
      }
      active = result['active_routing']?.toString();
    } catch (_) {
      if (!current()) return;
      profiles.clear();
      active = null;
      failed = true;
    } finally {
      if (current()) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final currentLabel = active == null
        ? null
        : (profiles[active] ?? active);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  busy
                      ? l.modelRoutingLoading
                      : failed
                      ? l.modelRoutingError
                      : currentLabel ?? l.modelRoutingEmpty,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: l.modelRoutingRefresh,
                onPressed: busy ? null : sync,
              ),
            ],
          ),
          if (!busy && !failed && profiles.isNotEmpty)
            Text(l.modelRoutingReadOnlyHint),
        ],
      ),
    );
  }
}
