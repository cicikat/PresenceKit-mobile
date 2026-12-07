import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presencekit_mobile/controllers/life_records_controller.dart';
import 'package:presencekit_mobile/l10n/l10n.dart';
import 'package:presencekit_mobile/models/app_models.dart';
import 'package:presencekit_mobile/models/life_record.dart';
import 'package:presencekit_mobile/services/life_records_service.dart';
import 'package:presencekit_mobile/widgets/life_records_widgets.dart';
import 'package:presencekit_mobile/widgets/life_section_shell.dart';
import 'package:presencekit_mobile/widgets/common_widgets.dart';

Map<String, dynamic> conflictRow({
  required String id,
  required String localTitle,
  required String serverTitle,
  int serverRevision = 4,
}) {
  final server = row(id)
    ..['title'] = serverTitle
    ..['revision'] = serverRevision
    ..['local_operations'] = [];
  return row(id, pending: true)
    ..['title'] = localTitle
    ..['local_operations'] = [
      {'state': 'conflict', 'action': 'upsert'},
    ]
    ..['conflict_record'] = Map<String, dynamic>.from(server);
}

Map<String, dynamic> row(
  String id, {
  String category = 'diet',
  String date = '2026-09-11',
  bool pending = false,
}) => {
  'id': id,
  'category': category,
  'occurred_on': date,
  'title': 'Record $id',
  'items': [
    {
      'name': 'Rice',
      'quantity': '1',
      'unit': 'bowl',
      'amount': '10.50',
      'currency': 'CNY',
    },
  ],
  'recognition_status': 'ready',
  'revision': 1,
  'local_operations': pending
      ? [
          {'state': 'queued'},
        ]
      : [],
};

class FakeLifeService extends LifeRecordsService {
  List<Map<String, dynamic>> rows = [];
  final List<String> calls = [];
  final List<Map<String, dynamic>> arguments = [];
  Future<Map<String, dynamic>> Function(Map<String, dynamic>)? onQuery;
  Future<Map<String, dynamic>> Function()? onSync;
  bool snapshotFails = false;
  bool saveFails = false;
  @override
  Future<dynamic> invoke(
    String method,
    String origin,
    String owner, [
    Map<String, dynamic> args = const {},
  ]) async {
    calls.add(method);
    arguments.add(args);
    if (method == 'save' && saveFails) {
      throw PlatformException(code: 'storage_error');
    }
    if (method == 'acceptServer') {
      final id = args['id'] as String;
      final index = rows.indexWhere((r) => r['id'] == id);
      if (index < 0) {
        throw PlatformException(code: 'conflict_unavailable');
      }
      final row = rows[index];
      final ops = (row['local_operations'] as List? ?? []).whereType<Map>();
      if (ops.every((op) => op['state'] != 'conflict')) {
        throw PlatformException(code: 'conflict_unavailable');
      }
      final server = row['conflict_record'];
      if (server is Map) {
        rows[index] = Map<String, dynamic>.from(server)
          ..['local_operations'] = [];
      } else {
        rows[index] = Map<String, dynamic>.from(row)..['local_operations'] = [];
      }
      return null;
    }
    return 'saved-id';
  }

  @override
  Future<Map<String, dynamic>> object(
    String method,
    String origin,
    String owner, [
    Map<String, dynamic> args = const {},
  ]) async {
    calls.add(method);
    arguments.add(args);
    if (method == 'sync') return onSync?.call() ?? {'status': 'unsupported'};
    if (method == 'query') {
      return onQuery?.call(args) ?? {'records': rows, 'next_cursor': null};
    }
    if (method == 'snapshot') {
      if (snapshotFails) throw PlatformException(code: 'storage_error');
      return {
        'records': rows,
        'queue': {
          'queued': rows
              .where((r) => (r['local_operations'] as List).isNotEmpty)
              .length,
        },
        'sync': {'status': 'unsupported'},
      };
    }
    return {'status': 'unsupported'};
  }

  @override
  Future<Uint8List?> image(String origin, String owner, String id) async =>
      null;
}

void main() {
  late FakeLifeService service;
  late LifeRecordsController controller;
  var owner = 'owner';
  var character = 'alpha';
  setUp(() {
    owner = 'owner';
    character = 'alpha';
    service = FakeLifeService();
    controller = LifeRecordsController(
      origin: () => 'https://example.test',
      owner: () => owner,
      character: () => character,
      service: service,
    );
  });
  tearDown(() => controller.dispose());

  test('character switch invalidates editor and clears visible state', () async {
    final previous = controller.realm;
    character = 'beta';
    controller.connectionChanged();
    expect(controller.records, isEmpty);
    expect(controller.realm, isNot(previous));
    expect(await controller.save(row('one'), null, expectedRealm: previous), isFalse);
  });

  test('operation, sync and recognition stay independent', () {
    final queued = LifeRecord(
      row('queued', pending: true)..['recognition_status'] = 'ready',
    );
    expect(queued.pending, isTrue);
    expect(queued.conflict, isFalse);
    expect(queued.failed, isFalse);
    expect(queued.deleted, isFalse);
    expect(queued.recognition, 'ready');
    expect(queued.revision, 1);

    final conflicted = LifeRecord(
      row('conflicted')
        ..['local_operations'] = [
          {'state': 'conflict', 'action': 'upsert'},
        ]
        ..['recognition_status'] = 'pending'
        ..['revision'] = 3,
    );
    expect(conflicted.pending, isTrue);
    expect(conflicted.conflict, isTrue);
    expect(conflicted.recognition, 'pending');
    expect(conflicted.revision, 3);

    final rejected = LifeRecord(
      row('rejected')
        ..['local_operations'] = [
          {'state': 'rejected'},
        ]
        ..['recognition_status'] = 'ready',
    );
    expect(rejected.failed, isTrue);
    expect(rejected.conflict, isFalse);
    expect(rejected.recognition, 'ready');

    final deleted = LifeRecord(row('gone')..['local_deleted'] = true);
    expect(deleted.deleted, isTrue);
    expect(deleted.pending, isFalse);
  });

  test('date, category and item text filter cached records', () async {
    service.rows = [
      row('today'),
      row('bill', category: 'bill'),
      row('old', date: '2025-01-01'),
    ];
    await controller.reload();
    controller.filters(
      category: 'diet',
      from: '2026-09-01',
      to: '2026-09-30',
      query: 'rice',
    );
    expect(controller.visible.map((r) => r.id), ['today']);
  });

  test('failed query preserves offline records and actionable error', () async {
    service.rows = [row('local', pending: true)];
    await controller.reload();
    service.onQuery = (_) async => throw PlatformException(code: 'http_404');
    await controller.search();
    expect(controller.visible.single.id, 'local');
    expect(controller.cacheOnly, isTrue);
    expect(controller.error, 'http_404');
  });

  test('server pagination preserves pending changes and uses cursor', () async {
    service.rows = [row('one'), row('two'), row('local', pending: true)];
    service.onQuery = (args) async {
      final filters = jsonDecode(args['filters'] as String);
      return filters['cursor'] == null
          ? {
              'records': [row('one')],
              'next_cursor': 'page-2',
            }
          : {
              'records': [row('two')],
              'next_cursor': null,
            };
    };
    await controller.search();
    expect(controller.visible.map((r) => r.id).toSet(), {'one', 'local'});
    await controller.search(more: true);
    expect(controller.visible.map((r) => r.id).toSet(), {
      'one',
      'two',
      'local',
    });
    expect(controller.cursor, isNull);
  });

  test(
    'late response from previous owner cannot populate current screen',
    () async {
      final pending = Completer<Map<String, dynamic>>();
      service.onQuery = (_) => pending.future;
      final search = controller.search();
      owner = 'new_owner';
      controller.connectionChanged();
      pending.complete({
        'records': [row('private')],
        'next_cursor': null,
      });
      await search;
      expect(controller.records, isEmpty);
    },
  );

  test('editor realm mismatch never sends data', () async {
    final expected = controller.realm;
    owner = 'other';
    expect(
      await controller.save(row('one'), null, expectedRealm: expected),
      isFalse,
    );
    expect(service.calls, isEmpty);
    expect(controller.error, 'account_changed');
  });

  test('durable save remains successful when refresh fails', () async {
    service.snapshotFails = true;
    expect(
      await controller.save(row('one'), null, expectedRealm: controller.realm),
      isTrue,
    );
    expect(service.calls.where((m) => m == 'save').length, 1);
  });

  test(
    'saving during an active sync immediately schedules another pass',
    () async {
      final firstSync = Completer<Map<String, dynamic>>();
      var passes = 0;
      service.onSync = () async {
        passes++;
        if (passes == 1) return firstSync.future;
        return {'status': 'ready'};
      };
      final running = controller.synchronize();
      await Future<void>.delayed(Duration.zero);
      expect(passes, 1);
      expect(
        await controller.save(
          row('new'),
          null,
          expectedRealm: controller.realm,
        ),
        isTrue,
      );
      expect(passes, 1);
      firstSync.complete({'status': 'ready'});
      await running;
      await Future<void>.delayed(Duration.zero);
      expect(passes, 2);
    },
  );

  test(
    'cache failure cannot prevent immediate upload after durable save',
    () async {
      service.snapshotFails = true;
      await controller.save(row('one'), null, expectedRealm: controller.realm);
      await Future<void>.delayed(Duration.zero);
      expect(service.calls, contains('sync'));
      expect(service.calls.where((m) => m == 'save'), hasLength(1));
    },
  );

  test(
    'reloading a conflict snapshot never auto-accepts the computer copy',
    () async {
      service.rows = [
        conflictRow(
          id: 'conflicted',
          localTitle: 'Local',
          serverTitle: 'Server',
        ),
      ];
      await controller.reload();
      await controller.synchronize();
      expect(service.calls, isNot(contains('acceptServer')));
      expect(controller.records.single.title, 'Local');
      expect(controller.records.single.conflict, isTrue);
    },
  );

  test(
    'acceptServer adopts the computer copy and leaves unrelated pending records',
    () async {
      service.rows = [
        conflictRow(
          id: 'conflicted',
          localTitle: 'Local',
          serverTitle: 'Server',
        ),
        row('other', pending: true)..['title'] = 'Other',
      ];
      await controller.reload();
      await controller.synchronize();
      expect(await controller.acceptServer('conflicted'), isTrue);
      expect(service.calls, contains('acceptServer'));
      expect(
        service.arguments[service.calls.indexOf('acceptServer')]['id'],
        'conflicted',
      );
      final resolved = controller.records.firstWhere(
        (r) => r.id == 'conflicted',
      );
      expect(resolved.pending, isFalse);
      expect(resolved.conflict, isFalse);
      expect(resolved.title, 'Server');
      expect(resolved.revision, 4);
      final other = controller.records.firstWhere((r) => r.id == 'other');
      expect(other.pending, isTrue);
      expect(other.title, 'Other');
    },
  );

  test('storage error does not report successful save', () async {
    service.saveFails = true;
    expect(
      await controller.save(row('one'), null, expectedRealm: controller.realm),
      isFalse,
    );
    expect(controller.error, 'storage_error');
  });

  Widget app(Widget child, {String locale = 'zh'}) => MaterialApp(
    locale: Locale(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  testWidgets('embedded records retain rows and queue actions without a second header', (tester) async {
    service.rows = [row('one', pending: true)];
    await controller.reload();
    await tester.pumpWidget(app(LifeSectionShell(
      c: YxPalette.light,
      route: AppRoute.lifeRecords,
      onRoute: (_) {},
      child: LifeRecordsPage(c: YxPalette.light, controller: controller, onBack: () {}),
    )));
    await tester.pumpAndSettle();
    expect(find.byType(PageHeader), findsNothing);
    expect(find.byType(LifeNavigationBar), findsOneWidget);
    expect(find.text('Record one'), findsOneWidget);
    final l = lookupAppLocalizations(const Locale('zh'));
    expect(find.byTooltip(l.lifeQueue), findsOneWidget);
    expect(find.byTooltip(l.lifeSync), findsOneWidget);
    await tester.tap(find.byTooltip(l.lifeQueue));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text(l.lifeClose));
    await tester.pumpAndSettle();
    expect(find.byType(LifeNavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('image descriptions participate in offline search', () async {
    service.rows = [
      row('image')..['recognition_description'] = 'Green vegetables',
    ];
    await controller.reload();
    controller.filters(query: 'vegetables');
    expect(controller.visible.single.id, 'image');
  });

  testWidgets('description is readable separately and saving preserves notes', (
    tester,
  ) async {
    final data = row('image')
      ..['note'] = 'My correction'
      ..['recognition_description'] = 'Visible food description'
      ..['captured_at'] = '2026-09-11T01:00:00Z';
    await tester.pumpWidget(
      app(
        LifeRecordEditor(
          controller: controller,
          record: LifeRecord(data),
          image: null,
          mime: null,
          expectedRealm: controller.realm,
        ),
      ),
    );
    expect(find.text('识别结果'), findsNothing);
    expect(find.text('Visible food description'), findsNothing);
    expect(find.text('导入识别'), findsOneWidget);
    expect(find.text('My correction'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final index = service.calls.indexOf('save');
    expect(index, greaterThanOrEqualTo(0));
    final saved = jsonDecode(service.arguments[index]['record'] as String);
    expect(saved['note'], 'My correction');
    expect(saved['recognition_description'], 'Visible food description');
  });

  test('recognition import preserves unmatched evidence and replaces fields', () {
    final plain = LifeRecognitionImport.parse('A bowl of rice');
    expect(plain.note, 'A bowl of rice');
    expect(plain.title, isNull);
    final fields = LifeRecognitionImport.parse(
      '{"title":"Lunch","note":"Warm","items":[{"name":"Rice","quantity":1}],"unknown":"keep"}',
    );
    expect(fields.title, 'Lunch');
    expect(fields.items!.single['name'], 'Rice');
    expect(fields.note, contains('Warm'));
    expect(fields.note, contains('keep'));
    final invalid = LifeRecognitionImport.parse('{"items":[42]}');
    expect(invalid.items, isNull);
    expect(invalid.note, contains('42'));
    expect(LifeRecognitionImport.parse('标题：午餐\n备注：米饭').title, '午餐');
  });

  testWidgets('confirmed import replaces note through existing save', (
    tester,
  ) async {
    final data = row('image')
      ..['note'] = 'Old note'
      ..['recognition_description'] = 'New description';
    await tester.pumpWidget(
      app(
        LifeRecordEditor(
          controller: controller,
          record: LifeRecord(data),
          image: null,
          mime: null,
          expectedRealm: controller.realm,
        ),
      ),
    );
    await tester.ensureVisible(find.text('导入识别'));
    await tester.tap(find.text('导入识别'));
    await tester.pump();
    expect(find.text('Old note'), findsNothing);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final saved = jsonDecode(
      service.arguments[service.calls.indexOf('save')]['record'] as String,
    );
    expect(saved['note'], 'New description');
    expect(saved['user_edited_fields'], contains('note'));
    expect(saved['recognition_description'], 'New description');
  });

  testWidgets(
    'page shows queued records and honest backend status in both languages',
    (tester) async {
      service.rows = [row('one', pending: true)];
      await controller.reload();
      final page = LifeRecordsPage(
        c: YxPalette.light,
        controller: controller,
        onBack: () {},
      );
      await tester.pumpWidget(app(page));
      expect(find.text('生活记录'), findsOneWidget);
      expect(find.textContaining('尚未接入'), findsOneWidget);
      expect(find.text('Record one'), findsOneWidget);
      await tester.pumpWidget(app(page, locale: 'en'));
      expect(find.text('Life records'), findsOneWidget);
      expect(find.textContaining('not integrated'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'night record is compact, readable and places actions at lower right',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final value = row('one')..['recognition_status'] = 'failed';
      service.rows = [value];
      await controller.reload();
      final key = GlobalKey();
      await tester.pumpWidget(
        app(
          RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: YxPalette.dark.surface,
              body: LifeRecordsPage(
                c: YxPalette.dark,
                controller: controller,
                onBack: () {},
              ),
            ),
          ),
          locale: 'en',
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byType(Card).last;
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      expect(tester.getSize(card).height, lessThan(190));
      final edit = find
          .descendant(of: card, matching: find.byType(TextButton))
          .first;
      final remove = find
          .descendant(of: card, matching: find.byType(TextButton))
          .last;
      expect(
        tester.getRect(remove).right,
        closeTo(tester.getRect(card).right - 12, 1),
      );
      expect(tester.getRect(edit).bottom, tester.getRect(remove).bottom);
      final label = tester.widget<Text>(
        find.descendant(of: card, matching: find.byType(Text)).at(1),
      );
      final background = YxPalette.dark.surfaceSoft.computeLuminance();
      expect(
        (label.style!.color!.computeLuminance() + .05) / (background + .05),
        greaterThan(4.5),
      );
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('build/review')
          ..createSync(recursive: true);
        await File(
          '${directory.path}/life-records-night.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      await tester.tap(edit);
      await tester.pumpAndSettle();
      final editorContext = tester.element(find.byType(LifeRecordEditor));
      final theme = Theme.of(editorContext);
      expect(theme.dialogTheme.backgroundColor, YxPalette.dark.surface);
      expect(theme.inputDecorationTheme.fillColor, YxPalette.dark.surfaceSoft);
      final foreground = theme.textTheme.bodyMedium!.color!.computeLuminance();
      final fill = theme.inputDecorationTheme.fillColor!.computeLuminance();
      expect((foreground + .05) / (fill + .05), greaterThan(4.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('queued record prefers queue status over recognition ready', (
    tester,
  ) async {
    service.rows = [
      row('one', pending: true)..['recognition_status'] = 'ready',
    ];
    await controller.reload();
    await tester.pumpWidget(
      app(
        LifeRecordsPage(
          c: YxPalette.light,
          controller: controller,
          onBack: () {},
        ),
      ),
    );
    expect(find.text('已存本机 · 等待同步'), findsOneWidget);
    expect(find.text('已识别 · 可校正'), findsNothing);
  });

  testWidgets('conflict offers computer version only and cancel keeps local', (
    tester,
  ) async {
    service.rows = [
      conflictRow(
        id: 'conflicted',
        localTitle: 'Local draft',
        serverTitle: 'Server',
      ),
    ];
    await controller.reload();
    await tester.pumpWidget(
      app(
        LifeRecordsPage(
          c: YxPalette.light,
          controller: controller,
          onBack: () {},
        ),
      ),
    );
    expect(find.text('电脑记录已变更，需要处理版本冲突。'), findsOneWidget);
    expect(find.text('采用电脑版本'), findsOneWidget);
    expect(find.text('查看 / 校正'), findsNothing);
    expect(find.text('删除记录'), findsNothing);
    await tester.tap(find.text('采用电脑版本'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(service.calls, isNot(contains('acceptServer')));
    expect(controller.records.single.title, 'Local draft');
    expect(controller.records.single.conflict, isTrue);
    await tester.tap(find.text('采用电脑版本'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(service.calls, contains('acceptServer'));
    expect(controller.records.single.title, 'Server');
    expect(controller.records.single.conflict, isFalse);
  });

  testWidgets('editor requires currency when an amount is provided', (
    tester,
  ) async {
    final record = row('one');
    (record['items'] as List).first['currency'] = '';
    await tester.pumpWidget(
      app(
        LifeRecordEditor(
          controller: controller,
          record: LifeRecord(record),
          image: null,
          mime: null,
          expectedRealm: controller.realm,
        ),
      ),
    );
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(find.text('填写金额时必须提供三字母币种'), findsOneWidget);
    expect(service.calls.where((m) => m == 'save'), isEmpty);
  });
}
