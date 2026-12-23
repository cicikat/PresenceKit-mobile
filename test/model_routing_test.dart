import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';

class _Store extends AppSettingsStore {
  @override
  Future<bool> isAllowedBaseUrl(String raw) async => true;
}

void main() {
  test(
    'profile selection uses authenticated PUT and reads the shared state',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var active = 'one';
      final methods = <String>[];
      server.listen((request) async {
        methods.add(request.method);
        expect(request.uri.path, '/settings/model-routing');
        expect(request.headers.value('authorization'), 'Bearer fixture');
        if (request.method == 'PUT') {
          final body = jsonDecode(await utf8.decoder.bind(request).join());
          expect(body, {'active_routing': 'two'});
          active = body['active_routing'] as String;
        }
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'active_routing': active}));
        await request.response.close();
      });
      final client = BackendClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        settingsStore: _Store(),
        httpClientFactory: () => HttpClient()..findProxy = (_) => 'DIRECT',
      );
      Future<Map<String, dynamic>> request([String? name]) =>
          client.modelRouting(
            token: 'fixture',
            canDispatch: () => true,
            activeRouting: name,
          );
      expect((await request())['active_routing'], 'one');
      await request('two');
      expect((await request())['active_routing'], 'two');
      expect(methods, ['GET', 'PUT', 'GET']);
    },
  );
}
