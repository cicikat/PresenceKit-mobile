import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/controllers/voice_input_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/widgets/chat_scene.dart';

void main() {
  testWidgets(
    'chat text and cursor survive visiting another page without sending',
    (tester) async {
      const store = AppSettingsStore();
      final controller = ChatController(
        backend: () =>
            BackendClient(baseUrl: 'http://127.0.0.1:1', settingsStore: store),
        token: () => null,
        settings: const SettingsStore(store),
        relay: const RelayStatusService(store),
        deliveryOrigin: () => 'http://127.0.0.1:1',
        deliveryOwner: () => 'test-owner',
        deliveryCharId: () => 'char-a',
      );
      addTearDown(controller.dispose);
      var chat = true;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StatefulBuilder(
            builder: (context, change) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    onPressed: () => change(() => chat = !chat),
                    child: const Text('Visit space / return'),
                  ),
                  Expanded(
                    child: chat
                        ? ChatScene(
                            c: YxPalette.light,
                            dark: false,
                            prefs: const YxPrefs(),
                            externalHeader: true,
                            profileDisplayName: 'Companion',
                            profileAvatarBytes: null,
                            controller: controller,
                            onOpenDrawer: () {},
                            onOpenSettings: () {},
                            onOpenAttach: () {},
                            onToggleTheme: () {},
                            onLockNow: () {},
                            onOpenOrderAccessibility: () {},
                            onOpenMeituan: () {},
                            onOpenTaobao: () {},
                            onShowOrderBubble: () {},
                            onVoiceRecordStart: () async => null,
                            onVoiceRecordStop: () async =>
                                const VoiceInputResult(),
                            onVoiceRecordCancel: () {},
                          )
                        : const Center(child: Text('Space')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '未发送\nhello');
      final field = tester
          .widget<TextField>(find.byType(TextField))
          .controller!;
      field.selection = const TextSelection(baseOffset: 1, extentOffset: 3);
      await tester.tap(find.text('Visit space / return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visit space / return'));
      await tester.pumpAndSettle();
      final restored = tester
          .widget<TextField>(find.byType(TextField))
          .controller!;
      expect(restored.text, '未发送\nhello');
      expect(
        restored.selection,
        const TextSelection(baseOffset: 1, extentOffset: 3),
      );
      expect(controller.sent, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
