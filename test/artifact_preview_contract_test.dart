import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:presencekit_mobile/widgets/artifact_reader.dart';
import 'package:presencekit_mobile/widgets/file_preview_panel.dart';
import 'package:presencekit_mobile/widgets/preview_colors.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/studio_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/studio_models.dart';
import 'package:presencekit_mobile/models/chat_artifact.dart';
import 'package:presencekit_mobile/models/artifact_preview.dart';
import 'package:presencekit_mobile/services/backend_client.dart';
import 'package:presencekit_mobile/services/app_settings_store.dart';
import 'package:presencekit_mobile/services/chat_artifact_saver.dart';
import 'package:presencekit_mobile/widgets/studio/studio_item_card.dart';
import 'package:presencekit_mobile/widgets/chat_artifact_widgets.dart';

const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const file = StudioItem(
  id: 'item',
  spaceId: 'space',
  ref: 'page.html',
  title: 'page.html',
  kind: 'file',
);

class Server extends BackendClient {
  Server()
    : super(
        baseUrl: 'http://localhost:9876',
        settingsStore: const AppSettingsStore(),
      );
  final offsets = <int>[];
  final paths = <String>[];
  var revised = false;
  var text = '<h1>🌙标题</h1>\r\n';
  Uint8List body = Uint8List(0);
  @override
  Future<Map<String, dynamic>> fetchStudioFilePage({
    required String token,
    required String spaceId,
    required String itemId,
    String? charId,
    int offset = 0,
  }) async {
    expect(spaceId, 'space');
    expect(itemId, 'item');
    expect(charId, 'role');
    expect(token, 'T');
    offsets.add(offset);
    return {
      'content': offset == 0 ? text : '<p>最后一段</p>',
      'item': {'revision': revised && offset > 0 ? 3 : 2},
      'truncated': offset == 0,
    };
  }

  @override
  Future<Uint8List> downloadChatArtifact(
    String path, {
    required String token,
    String? sessionId,
    void Function(int, int?)? onProgress,
    Duration timeout = const Duration(seconds: 60),
    int maxBytes = 2 * 1024 * 1024,
  }) async {
    paths.add(path);
    expect(token, 'T');
    expect(sessionId, 'S');
    return body;
  }

  @override
  Future<StudioSelfItemContent> fetchStudioSelfItem({
    required String token,
    required String path,
    String? charId,
  }) async => StudioSelfItemContent(
    path: path,
    content: 'authorized excerpt',
    truncated: true,
  );
}

class Saver extends ChatArtifactSaver {
  Uint8List? bytes;
  @override
  bool get available => true;
  @override
  Future<bool> saveBytes({
    required String filename,
    required String mime,
    required Uint8List bytes,
  }) async {
    this.bytes = bytes;
    return true;
  }
}

Widget host(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Scaffold(body: child),
);
StudioController controller(Server s) => StudioController(
  backend: () => s,
  charId: () => 'role',
  token: () => 'T',
  sessionId: () async => 'S',
);
void main() {
  test(
    'contract overrides legacy metadata and unknown future descriptors fail closed',
    () {
      expect(
        previewKind({'version': 1, 'kind': 'model'}, 'a.bin', 'text/plain'),
        PreviewKind.model,
      );
      expect(
        previewKind({'version': 2, 'kind': 'html'}, 'a.html', 'text/html'),
        PreviewKind.download,
      );
      for (final pair in [
        ('note.md', 'text/plain', PreviewKind.markdown),
        ('note.htm', 'text/plain; charset=utf-8', PreviewKind.html),
        ('a', 'application/xhtml+xml', PreviewKind.html),
        ('noextension', 'application/markdown', PreviewKind.markdown),
        ('x', 'application/yaml', PreviewKind.text),
        ('x', 'application/javascript', PreviewKind.text),
        ('file.obj', 'model/obj', PreviewKind.download),
        ('file.log', '', PreviewKind.text),
        ('file.ini', '', PreviewKind.text),
        ('file.sh', '', PreviewKind.text),
        ('sh', '', PreviewKind.download),
      ]) {
        expect(previewKind(null, pair.$1, pair.$2), pair.$3);
      }
      expect(
        previewKind(null, 'a.glb', 'application/octet-stream'),
        PreviewKind.model,
      );
    },
  );
  test('refuses mixed revisions before exposing multi-page body', () async {
    final s = Server()..revised = true;
    await expectLater(
      controller(s).loadSpaceFile(file),
      throwsA(isA<BackendException>()),
    );
  });
  testWidgets(
    'studio file fetches Unicode offsets, displays last section and exports exact CRLF',
    (t) async {
      final s = Server(), saver = Saver();
      await t.pumpWidget(
        host(
          StudioItemCard(
            c: YxPalette.light,
            controller: controller(s),
            item: file,
            saver: saver,
          ),
        ),
      );
      await t.tap(find.byWidgetPredicate((w) => w is OutlinedButton));
      await t.pumpAndSettle();
      expect(s.offsets, [0, s.text.runes.length]);
      expect(find.textContaining('最后一段'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('space-original')));
      await t.pumpAndSettle();
      expect(saver.bytes, utf8.encode('${s.text}<p>最后一段</p>'));
    },
  );
  testWidgets(
    'old self endpoint explicitly labels partial authorized text and cannot export it as original',
    (t) async {
      final s = Server();
      await t.pumpWidget(
        host(
          StudioItemCard(
            c: YxPalette.light,
            controller: controller(s),
            item: const StudioItem(
              id: 's',
              title: 's.md',
              kind: 'self_ref',
              ref: 's.md',
            ),
          ),
        ),
      );
      await t.tap(find.byWidgetPredicate((w) => w is OutlinedButton));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('preview-excerpt')), findsOneWidget);
      expect(find.byKey(const ValueKey('space-original')), findsNothing);
    },
  );
  final html = [
    '<canvas></canvas><script type="module">/* fixture only */</script>',
    '<img src="https://invalid.example/no-image">',
    '<p hidden>Hidden fixture</p>',
    for (var i = 0; i < 130; i++) '<p>Letter line $i</p>',
    '<p>Tail marker</p>',
  ].join();
  for (final studio in [false, true]) {
    testWidgets(
      'interactive HTML shows static text and scrolls to tail in ${studio ? 'studio' : 'chat'}',
      (t) async {
        final s = Server()..body = utf8.encode(html);
        final c = controller(s);
        c.library = [
          const StudioItem(
            id: id,
            title: 'scene.html',
            ref: id,
            kind: 'artifact_ref',
            data: {'mime': 'text/html', 'previewable': true},
          ),
        ];
        final a = ChatArtifact.tryParse({
          'id': id,
          'filename': 'scene.html',
          'mime': 'text/html',
          'preview_v1': {'version': 1, 'kind': 'html'},
        })!;
        await t.pumpWidget(
          host(
            studio
                ? StudioItemCard(
                    c: YxPalette.light,
                    controller: c,
                    item: const StudioItem(
                      id: 'ref',
                      title: 'ref',
                      kind: 'artifact_ref',
                      ref: id,
                    ),
                  )
                : ArtifactMessage(
                    c: YxPalette.light,
                    artifacts: [a],
                    fetch: (a, {onProgress}) async => s.body,
                  ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(
          studio
              ? find.byWidgetPredicate((w) => w is OutlinedButton)
              : find.byKey(const ValueKey('artifact-preview')),
        );
        await t.pumpAndSettle();
        final content = find.byKey(const ValueKey('artifact-preview-text'));
        final staticText = t.widget<SelectableText>(content).data!;
        expect(staticText, endsWith('Tail marker'));
        expect(staticText, isNot(contains('fixture')));
        expect(staticText, isNot(contains('https://')));
        expect(find.textContaining('scripts do not run'), findsNothing);
        expect(find.byTooltip('Download original'), findsOneWidget);
        final viewport = find.byKey(const ValueKey('file-preview-scroll'));
        final scroll = t.widget<SingleChildScrollView>(viewport).controller!;
        expect(scroll.position.maxScrollExtent, greaterThan(0));
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await t.pumpAndSettle();
        expect(scroll.offset, scroll.position.maxScrollExtent);
        if (studio) {
          await t.tapAt(const Offset(1, 1));
        } else {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
        }
        await t.pumpAndSettle();
        expect(viewport, findsNothing);
        if (studio) expect(s.paths, ['/chat/artifacts/$id']);
      },
    );
  }

  testWidgets('chat preview hides prior scope content and original action', (
    t,
  ) async {
    final signal = ValueNotifier(0);
    addTearDown(signal.dispose);
    final artifact = ChatArtifact.tryParse({
      'id': id,
      'filename': 'letter.html',
      'mime': 'text/html',
      'preview_v1': {'version': 1, 'kind': 'html'},
    })!;
    await t.pumpWidget(
      host(
        ArtifactMessage(
          c: YxPalette.light,
          artifacts: [artifact],
          scopeChanges: signal,
          previewScope: () => signal.value,
          fetch: (artifact, {onProgress}) async => utf8.encode(
            '<canvas></canvas><script>/* no rendered content */</script>',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('artifact-download')));
    await t.pumpAndSettle();
    expect(find.text('Unable to read this item right now.'), findsOneWidget);
    expect(find.byTooltip('Download original'), findsOneWidget);
    signal.value++;
    await t.pumpAndSettle();
    expect(find.byTooltip('Download original'), findsNothing);
    expect(find.byKey(const ValueKey('file-preview-close')), findsOneWidget);
  });

  testWidgets(
    'opaque Studio file can be exported byte-exact from authorized original, not HTML preview',
    (t) async {
      final server = Server()
        ..body = Uint8List.fromList([103, 108, 84, 70, 0, 255, 13, 10]);
      final saver = Saver();
      await t.pumpWidget(
        host(
          StudioItemCard(
            c: YxPalette.light,
            controller: controller(server),
            saver: saver,
            item: const StudioItem(
              id: 'ref',
              title: 'model.glb',
              ref: id,
              kind: 'artifact_ref',
            ),
          ),
        ),
      );
      await t.tap(find.byWidgetPredicate((w) => w is OutlinedButton));
      await t.pumpAndSettle();
      expect(find.text('Unable to read this item right now.'), findsOneWidget);
      await t.tap(find.byTooltip('Download original'));
      await t.pumpAndSettle();
      expect(saver.bytes, server.body);
      expect(server.paths, ['/chat/artifacts/$id']);
    },
  );

  for (final route in ['chat', 'studio']) {
    testWidgets('320px dark long HTML scrolls to the end and closes: $route', (
      t,
    ) async {
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final html =
          '<style>body{color:white;background:#131620}</style>'
          '${'<p>A long paragraph with a line break.<br>第二行。</p>' * 30}'
          '<p>END-OF-DOCUMENT</p>';
      final server = Server()..text = html;
      final c = controller(server);
      addTearDown(c.dispose);
      final artifact = ChatArtifact.tryParse({
        'id': id,
        'filename': 'very-long-name-for-this-narrow-phone.html',
        'mime': 'text/html',
      })!;
      await t.pumpWidget(
        host(
          route == 'chat'
              ? ArtifactMessage(
                  c: YxPalette.dark,
                  artifacts: [artifact],
                  fetch: (a, {onProgress}) async => utf8.encode(html),
                )
              : StudioItemCard(c: YxPalette.dark, controller: c, item: file),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(
        route == 'chat'
            ? find.byKey(const ValueKey('artifact-preview'))
            : find.byWidgetPredicate((w) => w is OutlinedButton),
      );
      await t.pumpAndSettle();
      final scroll = find.byKey(const ValueKey('file-preview-scroll'));
      final last = find.text('END-OF-DOCUMENT');
      expect(t.getTopLeft(last).dy, greaterThan(t.getBottomLeft(scroll).dy));
      for (var i = 0; i < 18 && last.hitTestable().evaluate().isEmpty; i++) {
        await t.drag(scroll, const Offset(0, -330));
        await t.pumpAndSettle();
      }
      expect(last.hitTestable(), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('file-preview-close')));
      await t.pumpAndSettle();
      expect(find.byType(FilePreviewPanel), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  const authored = '''
    <style>:root{--ink:#ffda91} body{background:#111628;color:#e1ebff}
    .letter{padding:14px;border-radius:13px;border:1px solid #677ab3}
    .letter h1{color:var(--ink);text-align:center;font-size:26px}
    .hide{display:none}.black{color:#000;background-color:transparent} .paper{background:#fafafa;color:#171717}
    </style>
    <section class="letter"><h1>Starlight</h1><p class="black">Read me</p>
    <p class="paper">Paper</p><p class="hide">secret fixture</p>
    <div><em>soft</em> and <strong>bold</strong></div>
    <img src="https://no.example/track" alt="image omitted">
    <iframe src="file:///private">not for display</iframe>
    <script>javascript:unsafe()</script>
    </section>''';
  for (final route in ['chat', 'studio', 'inline']) {
    testWidgets(
      'offline styles, text contrast and inert resources through $route',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final server = Server()..text = authored;
        final c = controller(server);
        final a = ChatArtifact.tryParse({
          'id': id,
          'filename': 'letter.html',
          'mime': 'text/html',
        })!;
        await t.pumpWidget(
          host(
            route == 'chat'
                ? ArtifactMessage(
                    c: YxPalette.dark,
                    artifacts: [a],
                    fetch: (a, {onProgress}) async => utf8.encode(authored),
                  )
                : StudioItemCard(
                    c: YxPalette.dark,
                    controller: c,
                    item: route == 'inline'
                        ? const StudioItem(
                            id: 'inline',
                            kind: 'html',
                            title: 'Letter',
                            html: authored,
                          )
                        : file,
                  ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(
          route == 'chat'
              ? find.byKey(const ValueKey('artifact-preview'))
              : find.byWidgetPredicate((w) => w is OutlinedButton),
        );
        await t.pumpAndSettle();
        final doc = find.byKey(const ValueKey('artifact-preview-text'));
        final blocks = t
            .widgetList<SelectableText>(
              find.descendant(of: doc, matching: find.byType(SelectableText)),
            )
            .toList();
        SelectableText line(String value) =>
            blocks.singleWhere((s) => s.data == value);
        final h1 = line('Starlight');
        expect(h1.style!.color, const Color(0xffffda91));
        expect(h1.style!.fontSize, 26);
        expect(h1.textAlign, TextAlign.center);
        expect(line('Paper').style!.color, const Color(0xff171717));
        expect(
          previewContrast(
            line('Read me').style!.color!,
            const Color(0xff111628),
          ),
          greaterThanOrEqualTo(4.5),
        );
        final rich = blocks.firstWhere(
          (s) => s.textSpan?.toPlainText() == 'soft and bold',
        );
        expect(
          rich.textSpan!.children!.first.style!.fontStyle,
          FontStyle.italic,
        );
        expect(
          rich.textSpan!.children!.last.style!.fontWeight,
          FontWeight.bold,
        );
        expect(
          find.descendant(of: doc, matching: find.byType(Image)),
          findsNothing,
        );
        final visible = blocks
            .map((s) => s.data ?? s.textSpan!.toPlainText())
            .join();
        expect(visible, contains('image omitted'));
        expect(visible, isNot(contains('secret fixture')));
        expect(visible, isNot(contains('not for display')));
        expect(visible, isNot(contains('unsafe')));
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final kind in [
    PreviewKind.text,
    PreviewKind.markdown,
    PreviewKind.html,
  ]) {
    testWidgets(
      '$kind: custom dark dialog in a light MaterialApp stays readable',
      (t) async {
        final surface = YxPalette.dark.surface;
        await t.pumpWidget(
          host(
            FilePreviewPanel(
              title: 'Document',
              surface: surface,
              body: ArtifactReader(
                kind: kind,
                text: kind == PreviewKind.html ? '<p>Read</p>' : 'Read',
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        void readable(Color? fg, Color bg) =>
            expect(previewContrast(fg!, bg), greaterThanOrEqualTo(4.5));
        readable(t.widget<Text>(find.text('Document')).style!.color, surface);
        final preview = find.byKey(const ValueKey('artifact-preview-text'));
        if (kind == PreviewKind.markdown) {
          final style = t.widget<MarkdownBody>(preview).styleSheet!;
          readable(style.p!.color, surface);
          readable(style.h1!.color, surface);
          readable(style.code!.color, style.code!.backgroundColor!);
          readable(
            style.blockquote!.color,
            (style.blockquoteDecoration as BoxDecoration).color!,
          );
        } else {
          readable(t.widget<SelectableText>(preview).style!.color, surface);
        }
      },
    );
  }
}
