import 'package:flutter/material.dart';

import '../controllers/dream_controller.dart';

Future<void> showDreamSessionSheet(
  BuildContext context,
  DreamController controller,
) async {
  final original = controller.state!;
  final generation = controller.bookGeneration;
  final active = original.isActive;
  final mode = active ? original.dreamMode : controller.selectedMode;
  final values = <String, dynamic>{if (!active) ...controller.sessionChoices};
  Map<String, dynamic>? preview;
  final effective = original.sessionSpec?['effective'] as Map? ?? const {};
  bool saving = false;
  String? error;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, redraw) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('本场设置', style: Theme.of(context).textTheme.titleLarge),
                for (final field in original.sessionFields)
                  if ((field['modes'] as List).contains(mode))
                    Builder(
                      builder: (_) {
                        final key = field['key'] as String;
                        final label = field['label'] as String;
                        final value =
                            values[key] ?? (active ? effective[key] : null);
                        if (key == 'relationship_text' &&
                            (values['relationship'] ??
                                    effective['relationship']) !=
                                'custom') {
                          return const SizedBox.shrink();
                        }
                        final options = field['flag'] == true
                            ? {true: '开', false: '关'}
                            : field['options'] as Map?;
                        if (active && field['live'] != true) {
                          return value == null
                              ? const SizedBox.shrink()
                              : ListTile(
                                  title: Text(label),
                                  subtitle: Text(
                                    (options?[value] ?? value).toString(),
                                  ),
                                );
                        }
                        void change(dynamic selected) => redraw(() {
                          preview = null;
                          if (selected == null || selected == '') {
                            values.remove(key);
                          } else {
                            values[key] = selected;
                          }
                        });
                        if (options == null) {
                          return TextFormField(
                            key: ValueKey(key),
                            initialValue: value?.toString(),
                            decoration: InputDecoration(labelText: label),
                            onChanged: change,
                          );
                        }
                        return DropdownButtonFormField<dynamic>(
                          key: ValueKey(key),
                          isExpanded: true,
                          value: value ?? '',
                          decoration: InputDecoration(labelText: label),
                          items: [
                            if (!active)
                              const DropdownMenuItem<dynamic>(
                                value: '',
                                child: Text('沿用开局设置'),
                              ),
                            for (final entry in options.entries)
                              DropdownMenuItem<dynamic>(
                                value: entry.key,
                                child: Text(entry.value.toString()),
                              ),
                          ],
                          onChanged: saving ? null : change,
                        );
                      },
                    ),
                if (!active)
                  TextButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final before = Map<String, dynamic>.of(values);
                            try {
                              final result = await controller.previewSession(
                                before,
                              );
                              if (context.mounted &&
                                  values.toString() == before.toString()) {
                                redraw(() {
                                  preview = result;
                                  error = null;
                                });
                              }
                            } catch (_) {
                              if (context.mounted) {
                                redraw(() => error = '请核对玩法、身份和剧本选择');
                              }
                            }
                          },
                    child: const Text('预览本场'),
                  ),
                if (preview != null)
                  for (final f in original.sessionFields)
                    if ((f['modes'] as List).contains(mode) &&
                        preview![f['key']] != null)
                      Text(
                        "${f['label']} · ${f['options']?[preview![f['key']]] ?? (f['flag'] == true ? (preview![f['key']] == true ? '开' : '关') : preview![f['key']])}",
                      ),
                if (error != null) Text(error!),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (controller.bookGeneration != generation ||
                              controller.state?.dreamId != original.dreamId) {
                            Navigator.pop(context);
                            return;
                          }
                          redraw(() => saving = true);
                          try {
                            if (!active || values.isNotEmpty) {
                              await controller.chooseSession(
                                Map.of(values),
                                original,
                              );
                            }
                            if (context.mounted) Navigator.pop(context);
                          } catch (_) {
                            if (context.mounted) {
                              redraw(() {
                                saving = false;
                                error = '未保存，请重新打开本场设置核对';
                              });
                            }
                          }
                        },
                  child: Text(active ? '下一轮生效' : '用于本场'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
