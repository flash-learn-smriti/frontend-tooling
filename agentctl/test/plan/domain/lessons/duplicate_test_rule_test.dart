import 'package:agentctl/src/plan/domain/lessons/duplicate_test_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../support/recording_shell.dart';

const String _kNew = 'packages/p/test/b/x_test.dart';
const String _kExisting = 'packages/p/test/a/x_test.dart';

String _dupIssue(String file, String other) =>
    'docs/specs/topic/chains/01-a/01-01-a.md: tests: $file duplicates the '
    'existing $other: extend that file, or name it in the step';

void main() {
  Workspace newWs() =>
      Workspace('/w', RecordingShell(), files: MemoryFileStore())
        ..write('packages/p/pubspec.yaml', 'name: p\n');

  Step stepOf({
    List<String> testFiles = const <String>[_kNew],
    String body = '- x',
    String packages = 'p',
  }) {
    final String tests = <String>[
      for (final String f in testFiles)
        '  - file: $f\n    cases:\n      - "case"\n',
    ].join();
    final String source =
        '---\nid: 01-01\npackages: [$packages]\n'
        'files:\n  - packages/p/lib/a.dart\n'
        'tests:\n$tests'
        "---\n# 01-01\n\n## Do\n\n$body\n\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  group('duplicate test rule', () {
    test('a new test file whose basename exists elsewhere is flagged', () {
      final Workspace ws = newWs()..write(_kExisting, '');
      expect(
        duplicateTestIssues(ws, stepOf()),
        orderedEquals(<dynamic>[
          allOf(
            contains('duplicates the existing'),
            contains(_kNew),
            contains(_kExisting),
            startsWith('docs/specs/topic/chains/01-a/01-01-a.md: '),
          ),
        ]),
      );
    });

    test('a step body naming the existing file is exempt', () {
      final Workspace ws = newWs()..write(_kExisting, '');
      expect(
        duplicateTestIssues(ws, stepOf(body: '- Extend `$_kExisting`.')),
        isEmpty,
      );
    });

    test('a tests: file that already exists is not flagged', () {
      final Workspace ws = newWs()
        ..write(_kExisting, '')
        ..write(_kNew, '');
      expect(duplicateTestIssues(ws, stepOf()), isEmpty);
    });

    test('a new test file with a unique basename is not flagged', () {
      final Workspace ws = newWs()..write('packages/p/test/a/y_test.dart', '');
      expect(duplicateTestIssues(ws, stepOf()), isEmpty);
    });

    test('a same-named non-test or other-package file is ignored', () {
      final Workspace ws = newWs()
        ..write('packages/p/lib/x_test.dart.txt', '')
        ..write('packages/q/test/a/x_test.dart', '');
      expect(duplicateTestIssues(ws, stepOf()), isEmpty);
    });

    test('an unknown package yields no issues', () {
      final Workspace ws = Workspace(
        '/w',
        RecordingShell(),
        files: MemoryFileStore(),
      )..write(_kExisting, '');
      expect(duplicateTestIssues(ws, stepOf()), isEmpty);
    });

    test('several existing copies are each named, in sorted path order', () {
      final Workspace ws = newWs()
        ..write('packages/p/test/c/x_test.dart', '')
        ..write(_kExisting, '');
      expect(duplicateTestIssues(ws, stepOf()), <String>[
        _dupIssue(_kNew, _kExisting),
        _dupIssue(_kNew, 'packages/p/test/c/x_test.dart'),
      ]);
    });

    test('a step body naming one of two copies still flags the other', () {
      final Workspace ws = newWs()
        ..write(_kExisting, '')
        ..write('packages/p/test/c/x_test.dart', '');
      expect(
        duplicateTestIssues(ws, stepOf(body: '- Extend `$_kExisting`.')),
        <String>[_dupIssue(_kNew, 'packages/p/test/c/x_test.dart')],
      );
    });

    test('each new test file in a step is checked, one issue per file', () {
      final Workspace ws = newWs()
        ..write(_kExisting, '')
        ..write('packages/p/test/a/z_test.dart', '');
      expect(
        duplicateTestIssues(
          ws,
          stepOf(testFiles: <String>[_kNew, 'packages/p/test/b/z_test.dart']),
        ),
        <String>[
          _dupIssue(_kNew, _kExisting),
          _dupIssue(
            'packages/p/test/b/z_test.dart',
            'packages/p/test/a/z_test.dart',
          ),
        ],
      );
    });

    test('a step over several packages is not checked', () {
      final Workspace ws = newWs()
        ..write(_kExisting, '')
        ..write('packages/q/pubspec.yaml', 'name: q\n');
      expect(duplicateTestIssues(ws, stepOf(packages: 'p, q')), isEmpty);
    });
  });
}
