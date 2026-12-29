import 'package:agentctl/src/plan/domain/existing_tests.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

Workspace _ws(Map<String, String> files) {
  final Workspace ws = Workspace(
    '/w',
    RecordingShell(),
    files: MemoryFileStore(),
  );
  files.forEach(ws.write);
  return ws;
}

String _pubspec(
  String name, {
  List<String> deps = const <String>[],
  List<String> devDeps = const <String>[],
}) =>
    'name: $name\n'
    'dependencies: {${deps.map((String d) => '$d: any').join(', ')}}\n'
    'dev_dependencies: {${devDeps.map((String d) => '$d: any').join(', ')}}\n';

String _rootPubspec(List<String> members) =>
    'name: frontend\nworkspace:\n${members.map((String m) => '  - $m\n').join()}';

ExistingTestHit _hit(String file, int line, String symbol) =>
    ExistingTestHit(file: file, line: line, symbol: symbol);

void main() {
  group('existingTestHits', () {
    test(
      'reports file, line and symbol of a whole-word reference in test/',
      () {
        final Workspace ws = _ws(<String, String>{
          'packages/demo/test/a_test.dart':
              "import 'x.dart';\n\nfinal t = OldIntent();\n",
        });
        final List<ExistingTestHit> hits = existingTestHits(
          ws,
          <String>['packages/demo'],
          <String>['OldIntent'],
        );
        expect(hits.map((ExistingTestHit h) => h.file).toList(), <String>[
          'packages/demo/test/a_test.dart',
        ]);
        expect(hits.single.line, 3);
        expect(hits.single.symbol, 'OldIntent');
      },
    );

    test('ignores a longer identifier that merely contains the symbol', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart':
            'final a = OldIntentCase();\nfinal b = MyOldIntent();\n',
      });
      expect(
        existingTestHits(ws, <String>['packages/demo'], <String>['OldIntent']),
        isEmpty,
      );
    });

    test('scans integration_test/ and test/harness/ of the package', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/integration_test/flow_test.dart': 'import OldIntent;\n',
        'packages/demo/test/harness/h.dart': '\nfinal x = OldIntent();\n',
      });
      final List<ExistingTestHit> hits = existingTestHits(
        ws,
        <String>['packages/demo'],
        <String>['OldIntent'],
      );
      expect(
        hits,
        // lint-allow: smriti/unordered-matchers — the scan order of the roots is not part of the contract
        unorderedEquals(<ExistingTestHit>[
          _hit('packages/demo/integration_test/flow_test.dart', 1, 'OldIntent'),
          _hit('packages/demo/test/harness/h.dart', 2, 'OldIntent'),
        ]),
      );
    });

    test('ignores references outside the test roots, such as lib/', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/lib/src/x.dart': 'class OldIntent {}\n',
        'packages/demo/README.md': 'OldIntent\n',
      });
      expect(
        existingTestHits(ws, <String>['packages/demo'], <String>['OldIntent']),
        isEmpty,
      );
    });

    test('reports one hit per symbol when a line names several symbols', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart': 'final x = OldIntent(OldHelper);\n',
      });
      expect(
        existingTestHits(
          ws,
          <String>['packages/demo'],
          <String>['OldIntent', 'OldHelper'],
        ),
        // lint-allow: smriti/unordered-matchers — the symbol order of a line is not part of the contract
        unorderedEquals(<ExistingTestHit>[
          _hit('packages/demo/test/a_test.dart', 1, 'OldIntent'),
          _hit('packages/demo/test/a_test.dart', 1, 'OldHelper'),
        ]),
      );
    });

    test('scans every package dir passed in', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart': 'OldIntent();\n',
        'packages/feature_a/test/b_test.dart': 'OldIntent();\n',
      });
      expect(
        existingTestHits(
          ws,
          <String>['packages/demo', 'packages/feature_a'],
          <String>['OldIntent'],
        ),
        // lint-allow: smriti/unordered-matchers — the order of package dirs is not part of the contract
        unorderedEquals(<ExistingTestHit>[
          _hit('packages/demo/test/a_test.dart', 1, 'OldIntent'),
          _hit('packages/feature_a/test/b_test.dart', 1, 'OldIntent'),
        ]),
      );
    });

    test('returns nothing when no symbols are given', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart': 'OldIntent();\n',
      });
      expect(
        existingTestHits(ws, <String>['packages/demo'], <String>[]),
        isEmpty,
      );
    });

    test('matches a symbol with dots as literal text, not as a pattern', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart':
            'final a = OldXIntent();\nfinal b = Old.Intent();\n',
      });
      expect(
        existingTestHits(ws, <String>['packages/demo'], <String>['Old.Intent']),
        <ExistingTestHit>[
          _hit('packages/demo/test/a_test.dart', 2, 'Old.Intent'),
        ],
      );
    });

    test('a repeated symbol yields one hit per occurrence line', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart': 'OldIntent();\n',
      });
      expect(
        existingTestHits(
          ws,
          <String>['packages/demo'],
          <String>['OldIntent', 'OldIntent'],
        ),
        <ExistingTestHit>[
          _hit('packages/demo/test/a_test.dart', 1, 'OldIntent'),
        ],
      );
    });

    test(
      'orders hits by file path, then line, then the order of the symbols',
      () {
        final Workspace ws = _ws(<String, String>{
          'packages/demo/test/b_test.dart': 'OldIntent();\n',
          'packages/demo/test/a_test.dart': 'x;\nOldHelper(OldIntent);\n',
        });
        expect(
          existingTestHits(
            ws,
            <String>['packages/demo'],
            <String>['OldIntent', 'OldHelper'],
          ),
          <ExistingTestHit>[
            _hit('packages/demo/test/a_test.dart', 2, 'OldIntent'),
            _hit('packages/demo/test/a_test.dart', 2, 'OldHelper'),
            _hit('packages/demo/test/b_test.dart', 1, 'OldIntent'),
          ],
        );
      },
    );

    test('ignores non-Dart files under test/', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/notes.txt': 'OldIntent\n',
        'packages/demo/test/data.json': '{"OldIntent": 1}\n',
      });
      expect(
        existingTestHits(ws, <String>['packages/demo'], <String>['OldIntent']),
        isEmpty,
      );
    });
  });

  group('testFilesIn', () {
    test('lists Dart files under test/ and integration_test/, sorted and relative to the root', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/z_test.dart': '',
        'packages/demo/integration_test/a_test.dart': '',
        'packages/demo/test/harness/h.dart': '',
      });
      expect(testFilesIn(ws, <String>['packages/demo']), <String>[
        'packages/demo/integration_test/a_test.dart',
        'packages/demo/test/harness/h.dart',
        'packages/demo/test/z_test.dart',
      ]);
    });

    test(
      'skips non-Dart files and directories, even one named like a Dart file',
      () {
        final Workspace ws = _ws(<String, String>{
          'packages/demo/test/data.json': '{}',
          'packages/demo/test/readme.md': '',
        });
        ws.files.createDir(ws.abs('packages/demo/test/fixtures.dart'));
        expect(testFilesIn(ws, <String>['packages/demo']), isEmpty);
      },
    );

    test('a repeated package dir is scanned once and only the given packages are scanned', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/test/a_test.dart': '',
        'packages/other/test/b_test.dart': '',
      });
      expect(
        testFilesIn(ws, <String>['packages/demo', 'packages/demo']),
        <String>['packages/demo/test/a_test.dart'],
      );
    });

    test('a package with no test roots contributes nothing', () {
      final Workspace ws = _ws(<String, String>{
        'packages/demo/lib/src/a.dart': '',
      });
      expect(testFilesIn(ws, <String>['packages/demo']), isEmpty);
    });
  });

  group('testScopeDirs', () {
    Workspace graph() => _ws(<String, String>{
      'pubspec.yaml': _rootPubspec(<String>[
        'packages/demo',
        'packages/feature_a',
        'packages/feature_b',
        'packages/feature_c',
        'packages/feature_d',
        'packages/feature_e',
      ]),
      'packages/demo/pubspec.yaml': _pubspec('demo'),
      'packages/feature_a/pubspec.yaml': _pubspec(
        'feature_a',
        deps: <String>['demo'],
      ),
      'packages/feature_b/pubspec.yaml': _pubspec(
        'feature_b',
        deps: <String>['feature_a'],
      ),
      'packages/feature_c/pubspec.yaml': _pubspec('feature_c'),
      'packages/feature_d/pubspec.yaml': _pubspec(
        'feature_d',
        devDeps: <String>['demo'],
      ),
      'packages/feature_e/pubspec.yaml': _pubspec(
        'feature_e',
        deps: <String>['demo_extra'],
      ),
      'packages/outsider/pubspec.yaml': _pubspec(
        'outsider',
        deps: <String>['demo'],
      ),
    });

    test('includes the own package dir', () {
      expect(testScopeDirs(graph(), 'demo'), contains('packages/demo'));
    });

    test('includes workspace members that depend on the package directly', () {
      expect(
        testScopeDirs(graph(), 'demo'),
        // lint-allow: smriti/unordered-matchers — the dependant order is not part of the contract
        unorderedEquals(<String>[
          'packages/demo',
          'packages/feature_a',
          'packages/feature_d',
        ]),
      );
    });

    test('excludes members that only share a prefix with the package name', () {
      expect(
        testScopeDirs(graph(), 'demo'),
        isNot(contains('packages/feature_e')),
      );
    });

    test('excludes pubspecs that are not listed in the root workspace', () {
      expect(
        testScopeDirs(graph(), 'demo'),
        isNot(contains('packages/outsider')),
      );
    });

    test('transitive walks dependants of dependants', () {
      expect(
        testScopeDirs(graph(), 'demo', transitive: true),
        // lint-allow: smriti/unordered-matchers — the dependant order is not part of the contract
        unorderedEquals(<String>[
          'packages/demo',
          'packages/feature_a',
          'packages/feature_b',
          'packages/feature_d',
        ]),
      );
    });

    test('without transitive a second-level dependant is excluded', () {
      expect(
        testScopeDirs(graph(), 'demo'),
        isNot(contains('packages/feature_b')),
      );
    });
  });
}
