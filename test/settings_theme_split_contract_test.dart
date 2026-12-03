import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/widgets/settings_editor_widgets.dart';
import 'package:presencekit_mobile/widgets/theme_widgets.dart';

void main() {
  test(
    'legacy settings and theme barrels export the existing public widgets',
    () {
      expect(AvatarCropDialog, isNotNull);
      expect(ChatBackgroundEditorDialog, isNotNull);
      expect(ThemePaletteSheet, isNotNull);
      expect(SettingsRow, isNotNull);
      expect(ThemePresetManagerSheet, isNotNull);
      expect(ThemeColorEditorSheet, isNotNull);
      expect(FreeColorPicker, isNotNull);
    },
  );

  test(
    'theme widgets consume the controller rather than owning theme data',
    () {
      final management = File(
        'lib/widgets/theme/theme_management.dart',
      ).readAsStringSync();
      final editor = File(
        'lib/widgets/theme/theme_color_editor.dart',
      ).readAsStringSync();
      expect(management, contains('final ThemeController controller;'));
      expect(management, contains('controller.select('));
      expect(editor, contains('final ThemeColorPreset preset;'));
      expect(editor, contains('widget.preset.copyWith(name:'));
      expect(editor, isNot(contains('ThemeController()')));
    },
  );

  test('settings widgets do not bypass the controller/service layer', () {
    for (final path in [
      'lib/widgets/settings_widgets.dart',
      'lib/widgets/settings/dream_settings_section.dart',
      'lib/widgets/settings/image_editors.dart',
      'lib/widgets/settings/settings_shared_widgets.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(
        source,
        isNot(contains('services/backend_client.dart')),
        reason: path,
      );
    }
  });
}
