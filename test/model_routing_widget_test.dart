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
  int writeCalls = 0;
  bool failLoad = false;

  @override
  Future<Map<String, dynamic>> modelRouting({
    required String token,
    required bool Function() canDispatch,
    String? activeRouting,
  }) async {
    if (activeRouting != null) {
      writeCalls++;
      throw StateError('mobile should stay read-only');
    }
    if (failLoad) throw StateError('offline');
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
    'displays active profile read-only, refreshes remote changes, and handles errors',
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
      expect(find.byType(DropdownButton<String>), findsNothing);
      expect(find.text('one · A'), findsOneWidget);
      expect(find.textContaining('Read-only here'), findsOneWidget);

      api.selected = 'two';
      await tap(find.byIcon(Icons.refresh));
      expect(find.text('two · B'), findsOneWidget);

      api.failLoad = true;
      await tap(find.byIcon(Icons.refresh));
      expect(find.textContaining('Could not verify'), findsOneWidget);
      expect(api.writeCalls, 0);
    },
  );
}
