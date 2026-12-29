import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('lib_sources_test'));
  tearDown(() => root.deleteSync(recursive: true));

  void write(String rel, [String content = 'x']) => File(p.join(root.path, rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  test('readDartSources opens its directory and files through the given host files', () {
    write('packages/a/lib/x.dart');
    final RecordingHostFiles hostFiles = RecordingHostFiles();
    expect(
      readDartSources(
        root.path,
        p.join(root.path, 'packages', 'a'),
        files: hostFiles,
      ),
      <String, String>{'packages/a/lib/x.dart': 'x'},
    );
    expect(
      hostFiles.paths,
      containsAll(<String>[p.join(root.path, 'packages', 'a')]),
    );
  });

  test('isGeneratedDart names the ws test bundle entrypoints', () {
    expect(isGeneratedDart('packages/a/test/.ws_bundle_0.dart'), isTrue);
    expect(
      isGeneratedDart('packages/a/test/golden/.ws_bundle_12.dart'),
      isTrue,
    );
    expect(isGeneratedDart('packages/a/test/ws_bundle_test.dart'), isFalse);
  });

  test('isGeneratedDart names build_runner, protoc, drift (schema dumps included), mock and gen-l10n output', () {
    for (final String ext in <String>[
      'g',
      'freezed',
      'gr',
      'config',
      'module',
      'mock',
      'mocks',
      'steps',
      'pb',
      'pbenum',
      'pbjson',
      'pbgrpc',
      'pbserver',
    ]) {
      expect(
        isGeneratedDart('packages/a/lib/x.$ext.dart'),
        isTrue,
        reason: ext,
      );
    }
    expect(
      isGeneratedDart('packages/design/lib/l10n/app_localizations.dart'),
      isTrue,
    );
    expect(
      isGeneratedDart('packages/s/test/drift/app/generated/schema_v1.dart'),
      isTrue,
    );
    expect(isGeneratedDart('packages/a/lib/x.dart'), isFalse);
    expect(isGeneratedDart('packages/a/lib/l10n/sub/x.dart'), isFalse);
  });

  test('readLintSources reads Dart, ARB and structure files of members, skipping the rest', () {
    write(
      'pubspec.yaml',
      'name: root\nworkspace:\n  - packages/a\n  - apps/smriti\n  - tool/ws_runner\n',
    );
    for (final String m in <String>[
      'packages/a',
      'apps/smriti',
      'tool/ws_runner',
    ]) {
      write('$m/pubspec.yaml', 'name: ${p.basename(m)}\n');
    }
    write('packages/a/lib/a.dart', 'a');
    write('packages/a/test/a_test.dart', 't');
    write('apps/smriti/integration_test/flow.dart', 'i');
    write('tool/ws_runner/bin/ws.dart', 'w');
    write('packages/a/lib/a.g.dart');
    write('packages/a/lib/l10n/app_en.dart');
    write('packages/a/build/lib/b.dart');
    write('packages/a/.dart_tool/x.dart');
    write('packages/a/lib/notes.txt');
    write('packages/other/lib/o.dart');
    write('tool/agentctl/lib/x.dart');
    write('packages/a/AGENTS.md', 'g');
    write('packages/a/lib/l10n/a_en.arb', 'e');
    write('packages/a/lib/src/.gitkeep', '');
    write('packages/a/l10n.yaml', 'arb-dir: lib/l10n\n');

    expect(readLintSources(root.path), <String, String>{
      'packages/a/pubspec.yaml': 'name: a\n',
      'apps/smriti/pubspec.yaml': 'name: smriti\n',
      'tool/ws_runner/pubspec.yaml': 'name: ws_runner\n',
      'packages/a/AGENTS.md': 'g',
      'packages/a/l10n.yaml': 'arb-dir: lib/l10n\n',
      'packages/a/lib/l10n/a_en.arb': 'e',
      'packages/a/lib/src/.gitkeep': '',
      'packages/a/lib/a.dart': 'a',
      'packages/a/test/a_test.dart': 't',
      'apps/smriti/integration_test/flow.dart': 'i',
      'tool/ws_runner/bin/ws.dart': 'w',
    });
  });

  Map<String, String> referenceRead(String rootPath, String dir) {
    final Map<String, String> out = <String, String>{};
    void walk(Directory d) {
      for (final FileSystemEntity e in d.listSync(followLinks: false)) {
        final String name = p.basename(e.path);
        if (e is Directory) {
          if (name == 'build' || name.startsWith('.')) {
            continue;
          }
          walk(e);
        } else if (e is File) {
          final String? rel = rootRelative(rootPath, e.path);
          if (rel != null && isLintSource(rel)) {
            out[rel] = e.readAsStringSync();
          }
        }
      }
    }

    final Directory d = Directory(dir);
    if (d.existsSync()) {
      walk(d);
    }
    return out;
  }

  test('readLintSources matches the reference walk, order included', () async {
    write(
      'pubspec.yaml',
      'name: root\nworkspace:\n  - packages/a\n  - packages/b\n  - apps/smriti\n',
    );
    for (final String m in <String>[
      'packages/a',
      'packages/b',
      'apps/smriti',
    ]) {
      write('$m/pubspec.yaml', 'name: ${p.basename(m)}\n');
      write('$m/AGENTS.md', 'g');
      write('$m/README.md', 'r');
      write('$m/analysis_options.yaml', 'o');
      write('$m/dart_test.yaml', 'd');
      write('$m/lib/l10n/en.arb', 'e');
      write('$m/lib/src/deep/er/est/x.dart');
      write('$m/lib/src/deep/er/est/x.g.dart', 'g');
      write('$m/lib/src/deep/er/y.freezed.dart', 'g');
      write('$m/lib/src/.gitkeep', '');
      write('$m/lib/.hidden/h.dart', 'h');
      write('$m/build/b.dart', 'b');
      write('$m/lib/build/nested.dart', 'b');
      write('$m/.dart_tool/t.dart', 't');
      write('$m/test/drift/app/generated/schema_v1.dart', 's');
      write('$m/test/a_test.dart', 't');
      write('$m/lib/notes.txt', 'n');
      for (int i = 0; i < 12; i++) {
        write('$m/lib/f$i.dart', '$i');
        write('$m/lib/d$i/g$i.dart', '$i');
      }
    }
    final Map<String, String> expected = <String, String>{
      for (final String m in <String>[
        'packages/a',
        'packages/b',
        'apps/smriti',
      ])
        ...referenceRead(root.path, p.join(root.path, m)),
    };
    final Map<String, String> actual = readLintSources(root.path);
    expect(<String>[...actual.keys], <String>[...expected.keys]);
    expect(actual, expected);
    expect(actual, isNotEmpty);
    final Directory outside = Directory.systemTemp.createTempSync('outside');
    addTearDown(() => outside.deleteSync(recursive: true));
    File(p.join(outside.path, 'o.dart')).writeAsStringSync('o');
    for (final String dir in <String>[
      root.path,
      '${root.path}/',
      '${root.path}/packages/../packages/a',
      '${root.path}/packages/a/',
      '${root.path}/apps/./smriti',
      p.join(root.path, 'nope'),
      outside.path,
    ]) {
      final Map<String, String> want = referenceRead(root.path, dir);
      final Map<String, String> got = readDartSources(root.path, dir);
      expect(<String>[...got.keys], <String>[...want.keys], reason: dir);
      expect(got, want, reason: dir);
    }
    final Map<String, String> parallel = await readLintSourcesParallel(
      root.path,
    );
    expect(<String>[...parallel.keys], <String>[...expected.keys]);
    expect(parallel, expected);
  });

  test(
    'isLintSource admits Dart, ARB and structure files and nothing else',
    () {
      expect(isLintSource('packages/a/lib/x.dart'), isTrue);
      expect(isLintSource('packages/a/lib/l10n/en.arb'), isTrue);
      expect(isLintSource('packages/a/lib/README.md'), isTrue);
      expect(isLintSource('packages/a/analysis_options.yaml'), isTrue);
      expect(isLintSource('packages/a/lib/x.g.dart'), isFalse);
      expect(isLintSource('packages/a/lib/l10n/app_en.dart'), isFalse);
      expect(isLintSource('packages/a/lib/notes.txt'), isFalse);
      expect(isLintSource('packages/a/lib/x.dart.bak'), isFalse);
      expect(isLintSource('packages/a/lib/CHANGELOG.md'), isFalse);
    },
  );

  test('isDartSource admits hand-written Dart only', () {
    expect(isDartSource('packages/a/lib/x.dart'), isTrue);
    expect(isDartSource('packages/a/lib/x.g.dart'), isFalse);
    expect(isDartSource('packages/a/lib/l10n/en.arb'), isFalse);
    expect(isDartSource('packages/a/AGENTS.md'), isFalse);
  });

  test(
    'rootRelative maps paths under the root to slash-separated relatives',
    () {
      expect(
        rootRelative('/work/host', '/work/host/packages/a/lib/a.dart'),
        'packages/a/lib/a.dart',
      );
      expect(
        rootRelative('/work/host/', '/work/host/packages/../apps/x.dart'),
        'apps/x.dart',
      );
      expect(rootRelative('/work/host', '/work/hostile/a.dart'), isNull);
      expect(rootRelative('/work/host', '/elsewhere/a.dart'), isNull);
    },
  );

  test('readDartSources of the root reads its own top-level structure and Dart files', () {
    write('pubspec.yaml', 'name: root\n');
    write('analysis_options.yaml', 'o');
    write('tool.dart', 't');
    write('notes.md', 'n');
    expect(readDartSources(root.path, root.path), <String, String>{
      'analysis_options.yaml': 'o',
      'pubspec.yaml': 'name: root\n',
      'tool.dart': 't',
    });
  });

  test('readDartSources of a missing or outside directory is empty', () {
    write('packages/a/lib/a.dart', 'a');
    final Directory outside = Directory.systemTemp.createTempSync('outside');
    addTearDown(() => outside.deleteSync(recursive: true));
    File(p.join(outside.path, 'o.dart')).writeAsStringSync('o');
    expect(readDartSources(root.path, p.join(root.path, 'missing')), isEmpty);
    expect(readDartSources(root.path, outside.path), isEmpty);
  });

  test('readDartSources does not follow symlinked directories', () {
    write('shared/s.dart', 's');
    write('packages/a/lib/a.dart', 'a');
    Link(p.join(root.path, 'packages/a/lib/linked'))
        .createSync(p.join(root.path, 'shared'));
    expect(
      readDartSources(root.path, p.join(root.path, 'packages/a')),
      <String, String>{'packages/a/lib/a.dart': 'a'},
    );
  });
}
