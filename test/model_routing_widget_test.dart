import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/connection_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart' show YxPalette;
import 'package:presencekit_mobile/widgets/model_routing_settings.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';

class _Store extends AppSettingsStore {
  @override
  Future<bool> isAllowedBaseUrl(String raw) async => true;
}

class _Profiles extends BackendClient {
  _Profiles()
    : super(baseUrl: 'https://example.invalid', settingsStore: _Store());
  String selected = 'one';
  bool reject = false;

  @override
  Future<Map<String, dynamic>> modelRouting({
    required String token,
    required bool Function() canDispatch,
    String? activeRouting,
  }) async {
    if (activeRouting != null) {
      if (reject) throw StateError('removed');
      selected = activeRouting;
      return {'active_routing': selected};
    }
    return {
      'active_routing': selected,
      'profiles': [
        {'name': 'one', 'model': 'A'},
        {'name': 'two', 'model': 'B'},
      ],
    };
  }
}

void main() {
  testWidgets(
    'switch, refresh after a remote change, and recover from a deleted choice',
    (tester) async {
      final api = _Profiles();
      final connection = ConnectionController(
        settingsStore: _Store(),
        backendClient: api,
      )..token = 'fixture';
      addTearDown(connection.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: ModelRoutingSettings(
              c: YxPalette.light,
              connection: connection,
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Global model routing'));
      final dropdown = find.byType(DropdownButton<String>);
      await tap(dropdown);
      await tap(find.text('two · B').last);
      expect(api.selected, 'two');
      expect(tester.widget<DropdownButton<String>>(dropdown).value, 'two');
      api.selected = 'one';
      await tap(find.byIcon(Icons.refresh));
      expect(tester.widget<DropdownButton<String>>(dropdown).value, 'one');
      api.reject = true;
      await tap(dropdown);
      await tap(find.text('two · B').last);
      expect(find.textContaining('Could not verify'), findsOneWidget);
      await tap(find.byIcon(Icons.refresh));
      expect(tester.widget<DropdownButton<String>>(dropdown).value, 'one');
    },
  );

}
