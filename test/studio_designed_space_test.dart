import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/studio_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/studio_models.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/widgets/studio/studio_hub_page.dart';

class _RealHttp extends HttpOverrides {}

class _AllowedStore extends AppSettingsStore {
  @override
  Future<bool> isAllowedBaseUrl(String raw) async => true;
}

Map<String, dynamic> _entry(
  String id, [
  String preview = 'title',
  int span = 1,
]) => {'item_id': id, 'preview': preview, 'span': span};

Map<String, dynamic> _view({List<Object>? entries}) => {
  'version': 1,
  'revision': 2,
  'title': 'Letters on the windowsill',
  'theme': 'forest',
  'columns': 3,
  'background': '#F4FFFF',
  'foreground': '#223333',
  'accent': '#133456',
  'sections': [
    {
      'title': 'Correspondence',
      'items':
          entries ??
          [
            _entry('letter', 'title', 2),
            _entry('untitled'),
            _entry('excerpt', 'excerpt'),
            _entry('complete', 'full'),
            _entry('html-file'),
          ],
    },
  ],
};

final _letter = List.generate(
  56,
  (i) => i == 55 ? 'The final line.' : 'Letter line $i',
).join('\n');
const _unnamedBody = 'The untitled note starts with a private phrase.';
Map<String, Object> _note(String id, String? title, String body) => {
  'id': id,
  'type': 'note',
  if (title != null) 'title': title,
  'data': {'text': body},
};

const _html =
    '<script>throw Error("cannot execute")</script>'
    '<img src="https://not-an-allowed-host.invalid/pixel.png">'
    '<p>Native reader final marker.</p>';

Map<String, dynamic> _space(Object? view) => {
  'id': 'sp-1',
  'name': 'Test space',
  'revision': 3,
  'items': [
    _note('letter', 'The envelope', _letter),
    _note('untitled', null, _unnamedBody),
    _note('excerpt', 'A small quote', 'A preview paragraph'),
    _note('complete', 'Complete note', 'This is inline'),
    {
      'id': 'html-file',
      'type': 'file',
      'title': 'Static HTML letter',
      'ref': 'inert.html',
    },
    _note('unplaced', 'Outside the design', 'Still in the original'),
    {
      ..._note('other', 'Foreign title', 'Foreign body'),
      'space_id': 'elsewhere',
    },
  ],
  if (view != null) 'view_v1': view,
};

void main() {
  test('strict view never replaces authorized items on invalid input', () {
    final project = {
      'entry': 'page.html',
      'html': '<script>unsupported</script>',
    };
    final valid = StudioSpace.fromJson({
      ..._space(_view()),
      'view_project_v1': project,
    })!;
    final projectOnly = StudioSpace.fromJson({
      ..._space(null),
      'view_project_v1': project,
    })!;
    expect(projectOnly.view, isNull);
    expect(projectOnly.items.map((item) => item.id), contains('unplaced'));
    expect(valid.view?.revision, 2);
    expect(valid.revision, 3);
    expect(valid.items.map((item) => item.id), isNot(contains('other')));
    final malformed = [
      {..._view(), 'version': 1.0},
      {..._view(), 'revision': 4},
      {..._view(), 'theme': 'custom'},
      {..._view(), 'foreground': 'url(https://invalid.example)'},
      {..._view(), 'background': '#222'},
      {..._view(), 'html': '<script>missing capability</script>'},
      _view()..remove('foreground'),
      _view(entries: [_entry('private-draft')]),
      _view(entries: [_entry('other')]),
      _view(entries: [_entry('letter', 'unknown')]),
      _view(entries: [_entry('letter', 'title', 4)]),
      _view(entries: [_entry('letter'), _entry('letter')]),
      _view(
        entries: [
          {..._entry('letter'), 'text': 'smuggled'},
        ],
      ),
      _view(entries: []),
    ];
    for (final raw in malformed) {
      final fallback = StudioSpace.fromJson(_space(raw))!;
      expect(fallback.view, isNull, reason: '$raw');
      expect(fallback.items.map((item) => item.id), contains('unplaced'));
    }
  });

  testWidgets(
    'Studio hub opens themed GET detail; native reader and fallback',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final seen = <(String, String, String?, String?)>[];
      var owner = 'char-a';
      Object? model = _view();
      final server = (await tester.runAsync(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((req) async {
          seen.add((
            req.method,
            req.uri.path,
            req.uri.queryParameters['char_id'],
            req.headers.value(HttpHeaders.authorizationHeader),
          ));
          req.response.headers.contentType = ContentType.json;
          final Object data;
          switch (req.uri.path) {
            case '/spaces':
              data = {
                'spaces': [
                  {'id': 'sp-1', 'name': 'Test space'},
                ],
              };
            case '/studio/library':
              data = {'items': []};
            case '/spaces/sp-1':
              data = _space(model);
            case '/spaces/sp-1/items/html-file/file':
              data = {
                'content': _html,
                'chars': _html.runes.length,
                'truncated': false,
                'item': {'revision': 1},
              };
            default:
              req.response.statusCode = 404;
              data = <String, Object?>{};
          }
          req.response.write(jsonEncode(data));
          await req.response.close();
        });
        return server;
      }))!;
      addTearDown(() async => server.close(force: true));

      final backend = BackendClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        settingsStore: _AllowedStore(),
        httpClientFactory: () =>
            HttpOverrides.runWithHttpOverrides(() => HttpClient(), _RealHttp()),
      );
      final controller = StudioController(
        backend: () => backend,
        token: () => 'synthetic-token',
        charId: () => owner,
      );
      addTearDown(controller.dispose);

      Future<void> until(Finder target) async {
        for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(target, findsWidgets);
        await tester.pumpAndSettle();
      }

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: StudioHubPage(c: YxPalette.light, controller: controller),
            ),
          ),
        );
      });
      await until(find.text('Test space'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Test space'));
        await tester.pump();
      });
      await until(find.text('Correspondence'));
      final envelope = find.byKey(const ValueKey('studio-view-item:letter'));
      final unnamed = find.byKey(const ValueKey('studio-view-item:untitled'));
      expect(tester.getTopLeft(envelope).dx, tester.getTopLeft(unnamed).dx);
      expect(
        tester.getTopLeft(envelope).dy,
        lessThan(tester.getTopLeft(unnamed).dy),
      );
      expect(find.text(_letter), findsNothing);
      expect(find.textContaining('The untitled note'), findsNothing);
      expect(find.text('A preview paragraph'), findsOneWidget);
      expect(find.text('This is inline'), findsOneWidget);
      expect(find.text('Outside the design'), findsNothing);

      await tester.tap(envelope);
      await tester.pumpAndSettle();
      final reader = find.byKey(const ValueKey('studio-reader:letter'));
      expect(reader, findsOneWidget);
      expect(find.textContaining('The final line.'), findsOneWidget);
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: reader, matching: find.byType(Scrollable)),
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await until(find.text('Correspondence'));

      final html = find.byKey(const ValueKey('studio-view-item:html-file'));
      await tester.drag(
        find.byKey(const PageStorageKey('studio-designed-space')),
        const Offset(0, -370),
      );
      await tester.pumpAndSettle();
      expect(html.hitTestable(), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(html);
        await tester.pump();
      });
      final readerText = find.byKey(const ValueKey('artifact-preview-text'));
      await until(readerText);
      expect(
        tester.widget<SelectableText>(readerText).data,
        'Native reader final marker.',
      );
      expect(find.textContaining('cannot execute'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('file-preview-close')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('All content · Original view'));
      await tester.pumpAndSettle();
      final original = find.byKey(
        const PageStorageKey('studio-original-space'),
      );
      expect(original, findsOneWidget);
      final scroller = find.descendant(
        of: original,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Outside the design'),
        400,
        scrollable: scroller,
      );
      expect(find.text('Still in the original'), findsOneWidget);
      expect(find.text('Foreign body'), findsNothing);

      await tester.tap(find.text('Designed view'));
      await tester.pumpAndSettle();
      model = _view(entries: [_entry('private-draft')]);
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Retry'));
        await tester.pump();
      });
      await until(original);
      expect(find.text('Letters on the windowsill'), findsNothing);
      expect(find.text('All content · Original view'), findsNothing);
      expect(
        seen,
        everyElement(
          predicate<(String, String, String?, String?)>(
            (r) =>
                r.$1 == 'GET' &&
                r.$3 == 'char-a' &&
                r.$4 == 'Bearer synthetic-token',
          ),
        ),
      );
      expect(
        seen.map((r) => r.$2),
        unorderedEquals([
          '/spaces',
          '/studio/library',
          '/spaces/sp-1',
          '/spaces/sp-1/items/html-file/file',
          '/spaces/sp-1',
        ]),
      );

      owner = 'char-b';
      controller.invalidateForIdentityChange();
      await tester.pumpAndSettle();
      expect(original, findsNothing);
      expect(find.text('The envelope'), findsNothing);
    },
  );
}
