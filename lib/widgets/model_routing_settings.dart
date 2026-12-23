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
  bool saving = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    sync();
  }

  Future<void> sync([String? name]) async {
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
      saving = name != null;
      failed = false;
    });
    try {
      if (name != null) {
        await backend.modelRouting(
          token: token,
          canDispatch: current,
          activeRouting: name,
        );
        if (!current()) return;
      }
      final result = await backend.modelRouting(
        token: token,
        canDispatch: current,
      );
      if (!current()) return;
      profiles.clear();
      for (final row in result['profiles'] as List) {
        final id = row['name'] as String;
        final model = row['model'] as String?;
        final label = (model ?? '').isEmpty ? row['chat_preset'] : model;
        profiles[id] = label == null || label == '' ? id : '$id · $label';
      }
      active = result['active_routing'] as String?;
    } catch (_) {
      if (!current()) return;
      profiles.clear();
      failed = true;
    } finally {
      if (current()) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  hint: Text(l.modelRoutingSelect),
                  value: profiles.containsKey(active) ? active : null,
                  items: [
                    for (final entry in profiles.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) {
                          if (value != null && value != active) sync(value);
                        },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: l.modelRoutingRefresh,
                onPressed: busy ? null : () => sync(),
              ),
            ],
          ),
          Text(
            busy
                ? (saving ? l.modelRoutingSaving : l.modelRoutingLoading)
                : failed
                ? l.modelRoutingError
                : profiles.isEmpty
                ? l.modelRoutingEmpty
                : l.modelRoutingHint,
          ),
        ],
      ),
    );
  }
}
