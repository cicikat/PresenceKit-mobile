import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/chat_draft_controller.dart';
import 'package:presencekit_mobile/controllers/voice_input_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/widgets/chat/composer.dart';

Widget app(Widget child) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

Widget composer(
  ChatDraft draft,
  Future<bool> Function(String) send, {
  VoidCallback? stop,
}) => Composer(
  generating: stop != null,
  onStopGeneration: stop,
  draft: draft,
  c: YxPalette.light,
  bubbleOpacity: 1,
  fontSize: 16,
  sending: false,
  onOpenAttach: () {},
  onSend: send,
  onVoiceRecordStart: () async => null,
  onVoiceRecordStop: () async => const VoiceInputResult(),
  onVoiceRecordCancel: () {},
);

void main() {
  testWidgets(
    '73: a second tap cannot stop, new input sends before first save',
    (tester) async {
      final draft = ChatDraft();
      addTearDown(draft.dispose);
      var stops = 0;
      final sent = <String>[];
      final first = Completer<bool>();
      await tester.pumpWidget(
        app(
          composer(draft, (text) {
            sent.add(text);
            return sent.length == 1 ? first.future : Future.value(true);
          }, stop: () => stops++),
        ),
      );
      await tester.enterText(find.byType(TextField), 'A');
      await tester.pump();
      await tester.tap(find.text('Send'));
      expect(draft.text, isEmpty);
      await tester.tap(find.text('Send'));
      await tester.enterText(find.byType(TextField), 'B');
      await tester.pump();
      await tester.tap(find.text('Send'));
      expect(sent, ['A', 'B']);
      expect(stops, 0);
      await tester.tap(find.byTooltip('Stop generating'));
      expect(stops, 1);
      first.complete(true);
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'failed acceptance keeps text; an old accepted version cannot erase later edits',
    (tester) async {
      final draft = ChatDraft();
      addTearDown(draft.dispose);
      var pending = Completer<bool>();
      await tester.pumpWidget(app(composer(draft, (_) => pending.future)));
      await tester.enterText(find.byType(TextField), 'first');
      await tester.pump();
      await tester.tap(find.text('Send'));
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(draft.text, 'first');

      pending = Completer<bool>();
      await tester.tap(find.text('Send'));
      await tester.enterText(find.byType(TextField), 'edited');
      await tester.enterText(find.byType(TextField), 'first');
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(draft.text, 'first');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'first',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('acceptance after navigation updates a remounted composer once', (
    tester,
  ) async {
    final draft = ChatDraft();
    addTearDown(draft.dispose);
    final accepted = Completer<bool>();
    var sends = 0;
    Future<bool> send(String _) {
      sends++;
      return accepted.future;
    }

    await tester.pumpWidget(app(composer(draft, send)));
    await tester.enterText(find.byType(TextField), 'queued text');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.tap(find.text('Send'));
    expect(sends, 1);
    await tester.pumpWidget(app(const Text('Space')));
    await tester.pumpWidget(app(composer(draft, send)));
    accepted.complete(true);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(sends, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'different roles, accounts, origins and realms never share input',
    (tester) async {
      final drafts = ChatDraftController();
      addTearDown(drafts.dispose);
      ChatDraft select({
        String character = 'char-a',
        String origin = 'https://node.invalid',
        String owner = 'owner-a',
        String credential = 'synthetic-a',
        String realm = 'reality',
      }) => drafts.select(
        origin: origin,
        owner: owner,
        character: character,
        credential: credential,
        realm: realm,
      );
      final a = select();
      await tester.pumpWidget(app(composer(a, (_) async => true)));
      await tester.enterText(find.byType(TextField), 'private draft A');
      for (final other in [
        select(character: 'char-b'),
        select(origin: 'https://other.invalid'),
        select(owner: 'owner-b'),
        select(credential: 'synthetic-b'),
        select(realm: 'dream'),
      ]) {
        await tester.pumpWidget(app(composer(other, (_) async => true)));
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        await tester.enterText(find.byType(TextField), 'another draft');
      }
      await tester.pumpWidget(app(composer(select(), (_) async => true)));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'private draft A',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
