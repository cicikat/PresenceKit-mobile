import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/models/phone_usage.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/phone_usage_bridge.dart';

class _Loopback extends AppSettingsStore {
  @override
  Future<bool> isAllowedBaseUrl(String raw) async =>
      Uri.parse(raw).host == '127.0.0.1';
}

class _Direct extends HttpOverrides {
  HttpClient open() => super.createHttpClient(null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const port = int.fromEnvironment('PK14_TEST_PORT');
  test(
    'PK14 real FastAPI lease, recent and weekly reads, pause and revoke',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(PhoneUsageBinding.channel, (
        MethodCall c,
      ) async {
        expect(c.method, 'saveState');
        return <String, dynamic>{};
      });
      final client = BackendClient(
        baseUrl: 'http://127.0.0.1:$port',
        settingsStore: _Loopback(),
        httpClientFactory: _Direct().open,
      );
      final binding = PhoneUsageBinding(
        client,
        'synthetic-mobile',
        'fixture-owner',
        'fixture-character',
      );
      bool live() => true;
      try {
        final initial = await binding.remote(live);
        expect(initial['status'], 'disabled');
        const policy = PhoneUsagePolicy(
          read: true,
          history: true,
          level: 'category',
        );
        await binding.commit(live, initial['revision'], policy);
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final projected = projectPhoneUsage(
          {
            'recent': {
              'observed_at': now,
              'status': 'available',
              'category': 'media',
              'continuous_seconds': 2222,
              'transition': 'background',
              'package': 'test.app',
            },
            'week': {
              'observed_at': now,
              'start_at': now - 8000,
              'timezone': 'UTC',
              'covered_days': 1,
              'period_days': 3,
              'interactive_seconds': 4612,
              'sessions': 7,
              'mixed_timezone': false,
              'top': [],
            },
          },
          const PhoneUsageSettings(
            enabled: true,
            statistics: true,
            policy: policy,
          ),
        );
        expect((await binding.post(live, projected))['status'], 'available');
        expect(
          (await binding.post(live, {'paused': true}))['status'],
          'paused',
        );
        await binding.commit(live, binding.revision, const PhoneUsagePolicy());
        expect((await binding.remote(live))['status'], 'disabled');
      } finally {
        messenger.setMockMethodCallHandler(PhoneUsageBinding.channel, null);
      }
    },
    skip: port == 0,
  );
}
