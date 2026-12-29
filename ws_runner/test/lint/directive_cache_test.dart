import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/src/lint/directive_cache.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const String _kRich = r'''
// leading comment
library;

import
  'package:a/a.dart'
  show A;
import 'b.dart'
    if (dart.library.io) 'b_io.dart';
export 'c.dart' hide C;
import 'd${1}.dart';
part 'e.dart';
/* block */ import 'dart:async';
''';

List<(String, int)> _fresh(String path, String source) => <(String, int)>[
  for (final UriDirective d in directivesOf(parseDart(path, source)))
    (d.uri, d.line),
];

String _storedHash(String file, String path) =>
    ((jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>)[path]
            as Map<String, dynamic>)['hash']
        as String;

void _writeEntry(String file, String path, String hash, String directives) {
  File(file)
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '{"$path": {"hash": "$hash", "directives": $directives}}',
    );
}

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

void main() {
  setUpAll(kFixtureHost.applyLayout);
  late Directory dir;
  late String file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('directive_cache_test');
    file = '${dir.path}/cache/pure_entry_directives.json';
  });

  tearDown(() => dir.deleteSync(recursive: true));

  group('DirectiveCache', () {
    test('a hit returns the list a fresh parse produces', () {
      final DirectiveCache cache = DirectiveCache.open(file)!;
      final List<(String, int)> first = cache.directivesFor(
        'lib/a.dart',
        _kRich,
      );
      final List<(String, int)> second = cache.directivesFor(
        'lib/a.dart',
        _kRich,
      );
      expect(first, _fresh('lib/a.dart', _kRich));
      expect(second, first);
      expect(
        first.map(((String, int) e) => e.$1),
        isNot(contains(r'd${1}.dart')),
      );
      expect(first.length, 5);
    });

    test('changing one byte misses and recomputes', () {
      final DirectiveCache cache = DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', "import 'a.dart';\n");
      expect(
        cache.directivesFor('lib/a.dart', "\nimport 'a.dart';\n"),
        <(String, int)>[('a.dart', 2)],
      );
      expect(
        cache.directivesFor('lib/a.dart', "import 'b.dart';\n"),
        <(String, int)>[('b.dart', 1)],
      );
    });

    test('same-length sources differing in one char do not collide', () {
      final DirectiveCache cache = DirectiveCache.open(file)!;
      for (final String a in <String>['a', 'b', 'c', 'x', 'y']) {
        for (final String b in <String>['a', 'b', 'c', 'x', 'y']) {
          final String src = "import '$a.dart';\nimport '$b.dart';\n";
          expect(cache.directivesFor('lib/p.dart', src), <(String, int)>[
            ('$a.dart', 1),
            ('$b.dart', 2),
          ]);
        }
      }
    });

    test('an entry written under the legacy sha1 key is not trusted', () {
      File(file)
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '{"lib/a.dart": {"sha1": "abc", "directives": [["z.dart", 9]]}}',
        );
      expect(
        DirectiveCache.open(file)!
            .directivesFor('lib/a.dart', "import 'x.dart';\n"),
        <(String, int)>[('x.dart', 1)],
      );
    });

    test('a corrupt, truncated or misshapen file opens as empty', () {
      for (final String content in <String>[
        '{"lib/a.dart": ',
        'not json',
        '[1, 2]',
        '{"lib/a.dart": 3}',
        '{"lib/a.dart": {"sha1": 1, "directives": "x"}}',
        '',
      ]) {
        File(file)
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
        final DirectiveCache cache = DirectiveCache.open(file)!;
        expect(
          cache.directivesFor('lib/a.dart', "import 'x.dart';\n"),
          <(String, int)>[('x.dart', 1)],
        );
      }
    });

    test('save then reopen reads the entries back', () {
      DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', _kRich)
        ..save();
      expect(File(file).existsSync(), isTrue);
      final DirectiveCache again = DirectiveCache.open(file)!;
      expect(
        again.directivesFor('lib/a.dart', _kRich),
        _fresh('lib/a.dart', _kRich),
      );
      expect(
        again.directivesFor('lib/a.dart', _kRich),
        _fresh('lib/a.dart', _kRich),
      );
    });

    test('save leaves no temp file beside the cache', () {
      DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', _kRich)
        ..save();
      expect(
        Directory(File(file).parent.path)
            .listSync()
            .map((FileSystemEntity e) => p.normalize(e.path)),
        <String>[p.normalize(file)],
      );
    });

    test('writes nothing when nothing changed', () {
      final DirectiveCache cache = DirectiveCache.open(file)!..save();
      expect(File(file).existsSync(), isFalse);
      cache
        ..directivesFor('lib/a.dart', _kRich)
        ..save();
      expect(File(file).existsSync(), isTrue);
      final DirectiveCache again = DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', _kRich);
      File(file).deleteSync();
      again.save();
      expect(File(file).existsSync(), isFalse);
    });

    test('reads and writes its file through the injected HostFiles', () {
      final _RecordingHostFiles host = _RecordingHostFiles();
      DirectiveCache.open(file, files: host)!
        ..directivesFor('lib/a.dart', _kRich)
        ..save();
      expect(host.paths, contains(file));
      expect(File(file).existsSync(), isTrue);
    });

    test('save does not reuse the pid-only temp name', () {
      Directory('$file.$pid.tmp').createSync(recursive: true);
      DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', _kRich)
        ..save();
      expect(File(file).existsSync(), isTrue);
    });

    test('two saves in one process leave only the cache file', () {
      final DirectiveCache cache = DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', _kRich)
        ..save()
        ..directivesFor('lib/b.dart', _kRich)
        ..save();
      expect(cache, isNotNull);
      expect(
        Directory(File(file).parent.path)
            .listSync()
            .map((FileSystemEntity e) => p.normalize(e.path)),
        <String>[p.normalize(file)],
      );
    });

    test('opening for a hash prunes the other hash directories', () {
      final String cacheDir = '${dir.path}/cache';
      final String hashed = '$cacheDir/new/pure_entry_directives.json';
      for (final String old in <String>['old1', 'old2', 'new']) {
        File('$cacheDir/$old/pure_entry_directives.json')
          ..createSync(recursive: true)
          ..writeAsStringSync('{}');
      }
      File('$cacheDir/old1/extra.txt').writeAsStringSync('x');
      DirectiveCache.open(hashed);
      expect(
        Directory(cacheDir)
            .listSync()
            .map(
              (FileSystemEntity e) =>
                  e.uri.pathSegments.where((String s) => s.isNotEmpty).last,
            )
            .toList(),
        <String>['new'],
      );
      expect(File(hashed).existsSync(), isTrue);
    });

    test('save into an unwritable location does not throw', () {
      final File blocker = File('${dir.path}/blocker')..writeAsStringSync('');
      final DirectiveCache cache = DirectiveCache.open(
        '${blocker.path}/x/cache.json',
      )!..directivesFor('lib/a.dart', _kRich);
      expect(cache.save, returnsNormally);
    });

    test('a save whose rename fails leaves no temp file behind', () {
      Directory(file).createSync(recursive: true);
      File('$file/child').writeAsStringSync('');
      final DirectiveCache cache = DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', _kRich);
      expect(cache.save, returnsNormally);
      expect(
        Directory(File(file).parent.path)
            .listSync()
            .map((FileSystemEntity e) => p.normalize(e.path)),
        <String>[p.normalize(file)],
      );
    });

    test(
      'opening for a hash keeps plain files beside the hash directories',
      () {
        final String cacheDir = '${dir.path}/cache';
        File('$cacheDir/old/pure_entry_directives.json')
          ..createSync(recursive: true)
          ..writeAsStringSync('{}');
        File('$cacheDir/new/pure_entry_directives.json')
          ..createSync(recursive: true)
          ..writeAsStringSync('{}');
        File('$cacheDir/stray.txt').writeAsStringSync('x');
        DirectiveCache.open('$cacheDir/new/pure_entry_directives.json');
        final List<String> names =
            Directory(cacheDir)
                .listSync()
                .map((FileSystemEntity e) => p.basename(e.path))
                .toList()
              ..sort();
        expect(names, <String>['new', 'stray.txt']);
      },
    );

    test('opening under a missing directory still yields a working cache', () {
      final String missing =
          '${dir.path}/absent/cache/pure_entry_directives.json';
      final DirectiveCache cache = DirectiveCache.open(missing)!;
      expect(
        cache.directivesFor('lib/a.dart', "import 'x.dart';\n"),
        <(String, int)>[('x.dart', 1)],
      );
      expect(Directory('${dir.path}/absent').existsSync(), isFalse);
    });

    test('an entry whose hash matches is returned as stored', () {
      const String src = "import 'x.dart';\n";
      DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', src)
        ..save();
      _writeEntry(
        file,
        'lib/a.dart',
        _storedHash(file, 'lib/a.dart'),
        '[["zz.dart", 9]]',
      );
      expect(
        DirectiveCache.open(file)!.directivesFor('lib/a.dart', src),
        <(String, int)>[('zz.dart', 9)],
      );
    });

    test('an entry with any malformed directive is dropped whole', () {
      const String src = "import 'x.dart';\n";
      DirectiveCache.open(file)!
        ..directivesFor('lib/a.dart', src)
        ..save();
      final String hash = _storedHash(file, 'lib/a.dart');
      for (final String bad in <String>[
        '[["zz.dart", 9], "bad"]',
        '[["zz.dart", "9"]]',
        '[["zz.dart"]]',
        '[["zz.dart", 9, 1]]',
        '[[1, 9]]',
        '["zz.dart"]',
      ]) {
        _writeEntry(file, 'lib/a.dart', hash, bad);
        expect(
          DirectiveCache.open(file)!.directivesFor('lib/a.dart', src),
          <(String, int)>[('x.dart', 1)],
          reason: bad,
        );
      }
    });

    test('a source with no directives caches and returns an empty list', () {
      const String src = 'void main() {}\n';
      final DirectiveCache cache = DirectiveCache.open(file)!;
      expect(cache.directivesFor('lib/a.dart', src), isEmpty);
      cache.save();
      expect(File(file).readAsStringSync(), contains('"directives":[]'));
      expect(
        DirectiveCache.open(file)!.directivesFor('lib/a.dart', src),
        isEmpty,
      );
    });
  });

  group('PureEntryRule with a cache', () {
    const String flutterPubspec =
        'name: core\ndependencies:\n  flutter:\n    sdk: flutter\n';
    final Map<String, String> fixture = <String, String>{
      'packages/core/pubspec.yaml': flutterPubspec,
      'packages/core/lib/pure.dart': "export 'src/a.dart';\n",
      'packages/core/lib/src/a.dart': "import 'package:core/core.dart';\n",
      'packages/core/lib/core.dart': "import 'package:flutter/widgets.dart';\n",
      'tool/t/lib/t.dart': "// c\nimport\n  'dart:ui';\n",
    };

    List<String> run(Map<String, String> s, PureEntryRule rule) => <String>[
      for (final LintViolation v in LintEngine(<LintRule>[rule]).run(s))
        '${v.path}:${v.line} ${v.message}',
    ];

    test('no cache, empty cache, warm cache and reopened cache agree', () {
      final List<String> expected = run(
        fixture,
        PureEntryRule(config: fixtureLint.pureEntry),
      );
      expect(expected, hasLength(2));
      final DirectiveCache cache = DirectiveCache.open(file)!;
      final PureEntryRule rule = PureEntryRule(
        config: fixtureLint.pureEntry,
        cache: cache,
      );
      expect(run(fixture, rule), expected);
      expect(run(fixture, rule), expected);
      expect(File(file).existsSync(), isTrue);
      expect(
        run(
          fixture,
          PureEntryRule(
            config: fixtureLint.pureEntry,
            cache: DirectiveCache.open(file),
          ),
        ),
        expected,
      );
    });

    test('a stale entry with different content is not used', () {
      final PureEntryRule rule = PureEntryRule(
        config: fixtureLint.pureEntry,
        cache: DirectiveCache.open(file),
      );
      run(fixture, rule);
      final Map<String, String> edited = <String, String>{
        ...fixture,
        'packages/core/lib/core.dart': '',
        'tool/t/lib/t.dart': "import 'dart:async';\n",
      };
      expect(run(edited, rule), isEmpty);
      expect(
        run(
          edited,
          PureEntryRule(
            config: fixtureLint.pureEntry,
            cache: DirectiveCache.open(file),
          ),
        ),
        isEmpty,
      );
    });

    test('entries for paths gone from the sources are dropped', () {
      run(
        fixture,
        PureEntryRule(
          config: fixtureLint.pureEntry,
          cache: DirectiveCache.open(file),
        ),
      );
      expect(File(file).readAsStringSync(), contains('tool/t/lib/t.dart'));
      final Map<String, String> smaller = <String, String>{...fixture}
        ..remove('tool/t/lib/t.dart');
      smaller['tool/t/lib/u.dart'] = "import 'dart:async';\n";
      run(
        smaller,
        PureEntryRule(
          config: fixtureLint.pureEntry,
          cache: DirectiveCache.open(file),
        ),
      );
      expect(
        File(file).readAsStringSync(),
        isNot(contains('tool/t/lib/t.dart')),
      );
    });
  });
}
