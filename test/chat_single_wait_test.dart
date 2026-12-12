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

import 'package:presencekit_mobile/services/mobile_outbox_store.dart';
import 'package:presencekit_mobile/widgets/chat_widgets.dart';
import 'package:presencekit_mobile/models/ui_layout.dart';

void main() {
  testWidgets(
    'sending shows one typing cue and the empty composer stays disabled',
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

      controller.sending = true;
      controller.controlBusy = true;
      controller.runtime.localWaitRequest = 'req';
      controller.runtime.outboxStates['req'] = OutboxState.sending;
      controller.sent.add(
        ChatMessage(role: 'you', requestId: 'req', time: '', text: 'hello'),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatScene(
              layout: DailyLayout.letter,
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
              onVoiceRecordStop: () async => const VoiceInputResult(),
              onVoiceRecordCancel: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(JumpingDots), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final button = find
          .ancestor(
            of: find.byIcon(Icons.arrow_upward_rounded),
            matching: find.byType(GestureDetector),
          )
          .first;
      expect(tester.widget<GestureDetector>(button).onTap, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
