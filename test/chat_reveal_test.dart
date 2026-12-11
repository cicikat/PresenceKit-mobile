import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_controller.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/session_scope.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/device_services.dart';
import 'package:presencekit_mobile/widgets/chat_widgets.dart';
import 'package:presencekit_mobile/widgets/anchored_chat_list.dart';

void main() {
  testWidgets('skip exposes every remaining segment after sending release', (
    tester,
  ) async {
    const store = AppSettingsStore();
    final backend = _LongReplyBackend();
    final controller = ChatController(
      backend: () => backend,
      token: () => 'test',
      settings: const SettingsStore(store),
      relay: const RelayStatusService(store),
      deliveryCharId: () => 'char-a',
      deliveryOwner: () => 'owner',
      resolvePresenceSession:
          ({required String charId, bool force = false}) async =>
              PresenceSessionGrant(
                sessionId: 'sess-$charId',
                charId: charId,
                ownerId: 'owner',
                domain: 'reality',
              ),
    );
    controller.send('hello');
    await tester.pump();
    expect(controller.sent.where((m) => m.role == 'him').length, 1);
    // 发送槽在回复确认后即释放（77da374），分段 reveal 独立播放，
    // 期间只有 himTyping 维持 true，下一条发送不再被动画阻塞。
    expect(controller.sending, isFalse);
    expect(controller.himTyping, isTrue);
    controller.skipReveal();
    await tester.pump();
    expect(controller.sent.where((m) => m.role == 'him').length, 3);
    expect(controller.sent.where((m) => m.role == 'reasoning').length, 1);
    expect(controller.sending, isFalse);
    expect(controller.himTyping, isFalse);
    await tester.pump(const Duration(seconds: 6));
    expect(controller.sent.where((m) => m.role == 'him').length, 3);
    controller.dispose();
  });

  testWidgets('later reply segments leave the history reader in place', (
    tester,
  ) async {
    const store = AppSettingsStore();
    final backend = _LongReplyBackend();
    final controller = ChatController(
      backend: () => backend,
      token: () => 'test',
      settings: const SettingsStore(store),
      relay: const RelayStatusService(store),
      deliveryCharId: () => 'char-a',
      deliveryOwner: () => 'owner',
      resolvePresenceSession:
          ({required String charId, bool force = false}) async =>
              PresenceSessionGrant(
                sessionId: 'sess-$charId',
                charId: charId,
                ownerId: 'owner',
                domain: 'reality',
              ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: controller,
          builder: (context, child) => AnchoredChatList(
            controller: controller.scrollController,
            rowIds: List<Object>.generate(
              60 + controller.sent.length,
              (i) => i,
            ),
            itemBuilder: (context, index) =>
                SizedBox(height: 60, child: Text('row $index')),
          ),
        ),
      ),
    );
    controller.scrollController.jumpTo(
      controller.scrollController.position.maxScrollExtent,
    );
    await tester.pump();
    controller.send('hello');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump();
    expect(controller.sent.where((m) => m.role == 'him').length, 1);

    await tester.drag(find.byType(AnchoredChatList), const Offset(0, 220));
    await tester.pump(const Duration(milliseconds: 600));
    final visible = tester.widgetList<Text>(find.byType(Text)).firstWhere((
      text,
    ) {
      final y = tester.getTopLeft(find.text(text.data!)).dy;
      return y >= 0 && y < 500;
    }).data!;
    final readingPosition = tester.getTopLeft(find.text(visible)).dy;
    final unreadBefore = controller.unreadHimCount;
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();

    expect(controller.sent.where((m) => m.role == 'him').length, 3);
    expect(
      tester.getTopLeft(find.text(visible)).dy,
      closeTo(readingPosition, 2),
    );
    expect(controller.showJumpToLatest, isTrue);
    expect(controller.unreadHimCount, unreadBefore + 2);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  test('a new reply loses its animation flag once reveal starts', () {
    const store = AppSettingsStore();
    final backend = BackendClient(
      baseUrl: 'http://127.0.0.1:8080',
      settingsStore: store,
    );
    final controller = ChatController(
      backend: () => backend,
      token: () => 'test-token',
      settings: const SettingsStore(store),
      relay: const RelayStatusService(store),
      deliveryCharId: () => 'char-a',
      deliveryOwner: () => 'owner',
      resolvePresenceSession:
          ({required String charId, bool force = false}) async =>
              PresenceSessionGrant(
                sessionId: 'sess-$charId',
                charId: charId,
                ownerId: 'owner',
                domain: 'reality',
              ),
    );
    final message = ChatMessage(
      role: 'him',
      text: '这是一条新回复',
      time: '现在',
      animate: true,
    );
    controller.sent.add(message);

    controller.markRevealStarted(message);

    expect(controller.sent.single.animate, isFalse);
    expect(controller.sent.single.text, message.text);
    controller.dispose();
  });

  test('settling a message preserves its IM metadata', () {
    final message = ChatMessage(
      role: 'you',
      text: 'reply',
      time: '10:24',
      dateKey: '2026-09-02',
      quotedText: 'quoted message',
      quotedLabel: 'him',
      failed: true,
      animate: true,
    );

    final settled = message.settled();

    expect(settled.animate, isFalse);
    expect(settled.dateKey, message.dateKey);
    expect(settled.quotedText, message.quotedText);
    expect(settled.quotedLabel, message.quotedLabel);
    expect(settled.failed, isTrue);
  });

  testWidgets('an in-progress reveal survives consuming its one-shot flag', (
    tester,
  ) async {
    var started = false;
    const text = '这是一条足够长的新回复，用来确认动画不会因为状态刷新而突然整块显示。';

    Widget build({required bool animate}) => MaterialApp(
      home: AnimatedRevealText(
        text: text,
        animate: animate,
        style: const TextStyle(),
        onRevealStarted: () => started = true,
      ),
    );

    await tester.pumpWidget(build(animate: true));
    await tester.pump();
    expect(started, isTrue);
    expect(find.text(text), findsNothing);

    await tester.pumpWidget(build(animate: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(text), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    expect(find.text(text), findsOneWidget);
  });
}

class _LongReplyBackend extends BackendClient {
  _LongReplyBackend()
    : super(
        baseUrl: 'http://127.0.0.1:8080',
        settingsStore: const AppSettingsStore(),
      );
  @override
  Future<BackendChatResponse> sendChat(
    String message, {
    required String token,
    ReplyTarget? replyTo,
    String? sessionId,
    String? voiceReceipt,
    String? requestId,
  }) async => BackendChatResponse.fromJson({
    'reply': '${'A' * 5000}\n\nSecond\n\nThird',
    'turn_id': 'canonical',
  });
  @override
  Future<MobileActivationResult> deactivateMobile({
    required String token,
  }) async => MobileActivationResult.fromJson({'ok': true, 'active': false});
}
