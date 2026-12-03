import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The completed splits stay under the generic cap. No widget network exceptions.
// Existing unrelated over-limit files remain frozen at their measured ceilings.
const Map<String, int> _lineCaps = <String, int>{
  // Work-order monoliths (measured 2026-12-03).
  'lib/controllers/chat_controller.dart': 650,
  'lib/widgets/chat_widgets.dart': 10,
  'lib/models/app_models.dart': 10,
  'lib/services/backend_client.dart': 318,
  'lib/widgets/capability_widgets.dart': 6,
  'lib/pages/app_shell.dart': 650,
  'lib/services/app_settings_store.dart': 32,
  'lib/widgets/life_records_widgets.dart': 6,
  'lib/widgets/capability/capability_sheet.dart': 650,
  'android/app/src/main/kotlin/com/presencekit/mobile/MainActivity.kt': 650,
  'android/app/src/main/kotlin/com/presencekit/mobile/MobileNotificationService.kt':
      650,

  // Pre-existing files already over the generic 650-line cap when this gate
  // was introduced. They are exempted at their measured size only, so they
  // can shrink but never grow.
  'lib/widgets/conversation_calendar_widgets.dart': 650,
};

const int _genericLineCap = 650;

// Pre-existing `lib/widgets/` files that import the backend client directly.
// The exemption is exact per file and import URI: a new file, or the same
// file importing the client through a different URI, fails the gate.

String _normalise(String path) => path.replaceAll('\\', '/');

bool _isGeneratedDart(String path) => path.startsWith('lib/l10n/generated/');

List<File> _dartFilesUnderLib() {
  return Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => _normalise(file.path).endsWith('.dart'))
      .where((file) => !_isGeneratedDart(_normalise(file.path)))
      .toList();
}

List<File> _kotlinFilesUnderAndroid() {
  return Directory('android')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => _normalise(file.path).endsWith('.kt'))
      // Build output is not hand-written source.
      .where((file) => !_normalise(file.path).contains('/build/'))
      .toList();
}

Iterable<String> _importUris(String source) sync* {
  final importPattern = RegExp(
    r'''^\s*import\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );
  for (final match in importPattern.allMatches(source)) {
    yield match.group(1)!;
  }
}

// True when a models/ file imports one of this package's upper layers.
// Only relative imports and this package's own package: URIs count;
// package:flutter/services.dart and similar SDK libraries do not.
bool _importsUpperLayer(String uri) {
  const layers = <String>['controllers', 'widgets', 'pages', 'services'];
  if (uri.startsWith('package:presencekit_mobile/')) {
    final rest = uri.substring('package:presencekit_mobile/'.length);
    return layers.any((layer) => rest.startsWith('$layer/'));
  }
  if (uri.startsWith('package:') || uri.startsWith('dart:')) {
    return false;
  }
  return uri.split('/').any((segment) => layers.contains(segment));
}

bool _isBackendClientImport(String uri) {
  return uri == 'services/backend_client.dart' ||
      uri.endsWith('/services/backend_client.dart') ||
      uri == 'package:presencekit_mobile/services/backend_client.dart';
}

void main() {
  group('flutter structure gate', () {
    test('monolith and exempted files only shrink from the Phase 0 caps', () {
      for (final entry in _lineCaps.entries) {
        final file = File(entry.key);
        expect(
          file.existsSync(),
          isTrue,
          reason: 'Capped file is missing: ${entry.key}',
        );
        final lineCount = file.readAsLinesSync().length;
        expect(
          lineCount,
          lessThanOrEqualTo(entry.value),
          reason:
              '${entry.key} has $lineCount lines, over its Phase 0 cap of '
              '${entry.value}. Split it instead of growing it, and tighten '
              'the cap in _lineCaps with the split.',
        );
      }
    });

    test(
      'every other hand-written Dart/Kotlin file stays within 650 lines',
      () {
        final offenders = <String>[];
        for (final file in <File>[
          ..._dartFilesUnderLib(),
          ..._kotlinFilesUnderAndroid(),
        ]) {
          final path = _normalise(file.path);
          if (_lineCaps.containsKey(path)) {
            continue;
          }
          final lineCount = file.readAsLinesSync().length;
          if (lineCount > _genericLineCap) {
            offenders.add('$path: $lineCount lines');
          }
        }
        expect(
          offenders,
          isEmpty,
          reason:
              'Files over the $_genericLineCap-line generic cap:\n'
              '${offenders.join('\n')}',
        );
      },
    );

    test('controllers do not import page or widget implementations', () {
      final offenders = <String>[];
      for (final file in _dartFilesUnderLib()) {
        final path = _normalise(file.path);
        if (!path.startsWith('lib/controllers/')) continue;
        for (final uri in _importUris(file.readAsStringSync())) {
          if (_importsUpperLayer(uri) &&
              (uri.contains('/widgets/') || uri.contains('/pages/'))) {
            offenders.add('$path -> $uri');
          }
        }
      }
      expect(
        offenders,
        isEmpty,
        reason:
            'Controllers must not depend on UI/composition layers:\n${offenders.join('\n')}',
      );
    });
    test('new settings and theme modules remain backend-client free', () {
      final files = <String>['lib/widgets/settings', 'lib/widgets/theme'];
      final offenders = <String>[];
      for (final file in _dartFilesUnderLib()) {
        final path = _normalise(file.path);
        if (!files.any(path.startsWith)) continue;
        for (final uri in _importUris(file.readAsStringSync())) {
          if (_isBackendClientImport(uri)) offenders.add('$path -> $uri');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'Settings/theme widgets use controllers, not BackendClient.',
      );
    });
    test('part and part of do not return under lib/', () {
      final partPattern = RegExp(
        r'''^\s*part\s+(of\s+)?['"]''',
        multiLine: true,
      );
      final offenders = <String>[];
      for (final file in _dartFilesUnderLib()) {
        if (partPattern.hasMatch(file.readAsStringSync())) {
          offenders.add(_normalise(file.path));
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'part/part of found in:\n${offenders.join('\n')}',
      );
    });

    test(
      'lib/models does not import controllers, widgets, pages or services',
      () {
        final offenders = <String>[];
        for (final file in _dartFilesUnderLib()) {
          final path = _normalise(file.path);
          if (!path.startsWith('lib/models/')) {
            continue;
          }
          for (final uri in _importUris(file.readAsStringSync())) {
            if (_importsUpperLayer(uri)) {
              offenders.add('$path -> $uri');
            }
          }
        }
        expect(
          offenders,
          isEmpty,
          reason:
              'lib/models must stay a leaf layer. Forbidden imports:\n'
              '${offenders.join('\n')}',
        );
      },
    );

    test(
      'lib/widgets does not import services/backend_client.dart directly',
      () {
        final offenders = <String>[];
        for (final file in _dartFilesUnderLib()) {
          final path = _normalise(file.path);
          if (!path.startsWith('lib/widgets/')) {
            continue;
          }
          for (final uri in _importUris(file.readAsStringSync())) {
            if (!_isBackendClientImport(uri)) {
              continue;
            }
            offenders.add('$path -> $uri');
          }
        }
        expect(
          offenders,
          isEmpty,
          reason:
              'Widgets must go through a controller instead of importing the '
              'backend client directly. New violations:\n'
              '${offenders.join('\n')}',
        );
      },
    );
    test('extracted collaborators do not import their composition roots', () {
      final offenders = <String>[];
      for (final file in _dartFilesUnderLib()) {
        final path = _normalise(file.path);
        final root = path.startsWith('lib/controllers/chat/')
            ? 'chat_controller.dart'
            : path.startsWith('lib/pages/shell/')
            ? 'app_shell.dart'
            : null;
        if (root == null) continue;
        for (final uri in _importUris(file.readAsStringSync())) {
          if (uri.endsWith('/$root')) offenders.add('$path -> $uri');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'Collaborators use state and callback ports.',
      );
    });
  });
}
