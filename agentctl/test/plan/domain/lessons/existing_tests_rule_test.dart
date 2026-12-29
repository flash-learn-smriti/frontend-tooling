import 'package:agentctl/src/plan/domain/lessons/existing_tests_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../support/recording_shell.dart';

const String _kPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

String _stillIssue(String path, String file) =>
    '$path: `OldDialog` is deleted but $file still references it; list the '
    'file in tests: or in removes: files:';

Workspace _newWs() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write('packages/p/pubspec.yaml', 'name: p\n');

Step _stepOf({
  String doBody = '- Delete `OldDialog` widget\n',
  List<String> testFiles = const <String>[],
  List<String> removesFiles = const <String>[],
  String packages = 'p',
}) {
  final String tests = testFiles.isEmpty
      ? ''
      : 'tests:\n${<String>[for (final String f in testFiles) '  - file: $f\n    cases:\n      - "case"\n'].join()}';
  final String removes = removesFiles.isEmpty
      ? ''
      : 'removes:\n  files: [${removesFiles.join(', ')}]\n';
  final String source =
      '---\nid: 01-01\npackages: [$packages]\ntdd: strict\n'
      'files:\n  - packages/p/lib/a.dart\n'
      '$tests$removes---\n# 01-01\n\n## Do\n\n$doBody\n'
      "## Don't\n\n- Delete `Keep` anything\n";
  return Step.parse(_kPath, source);
}

void main() {
  group('deleted symbol referenced by test files', () {
    test('an unlisted referencing test file is an issue naming the step, '
        'the symbol and the file', () {
      final List<String> issues = existingTestIssues(
        _newWs(),
        _stepOf(),
        referencing: (String dir, String symbol) => symbol == 'OldDialog'
            ? <String>['packages/p/test/old_test.dart']
            : <String>[],
      );
      expect(issues, hasLength(1));
      expect(issues.single, startsWith('$_kPath: '));
      expect(issues.single, contains('`OldDialog`'));
      expect(issues.single, contains('packages/p/test/old_test.dart'));
      expect(issues.single, contains('files:'));
    });

    test('a referencing file listed in tests: is not an issue', () {
      expect(
        existingTestIssues(
          _newWs(),
          _stepOf(testFiles: <String>['packages/p/test/old_test.dart']),
          referencing: (String dir, String symbol) => <String>[
            'packages/p/test/old_test.dart',
          ],
        ),
        isEmpty,
      );
    });

    test('a referencing file listed in removes: files: is not an issue', () {
      expect(
        existingTestIssues(
          _newWs(),
          _stepOf(removesFiles: <String>['packages/p/test/old_test.dart']),
          referencing: (String dir, String symbol) => <String>[
            'packages/p/test/old_test.dart',
          ],
        ),
        isEmpty,
      );
    });

    test('only the referencing files missing from both lists are reported', () {
      final List<String> issues = existingTestIssues(
        _newWs(),
        _stepOf(
          testFiles: <String>['packages/p/test/listed_test.dart'],
          removesFiles: <String>['packages/p/test/removed_test.dart'],
        ),
        referencing: (String dir, String symbol) => <String>[
          'packages/p/test/listed_test.dart',
          'packages/p/test/unlisted_test.dart',
          'packages/p/test/removed_test.dart',
        ],
      );
      expect(issues, hasLength(1));
      expect(issues.single, contains('packages/p/test/unlisted_test.dart'));
    });

    test('a deleted symbol no test references is not an issue', () {
      expect(
        existingTestIssues(
          _newWs(),
          _stepOf(),
          referencing: (String dir, String symbol) => <String>[],
        ),
        isEmpty,
      );
    });

    test('each deleted symbol is checked against its own references', () {
      final List<String> issues = existingTestIssues(
        _newWs(),
        _stepOf(doBody: '- Delete `OldDialog` widget\n- Remove `OldCard`\n'),
        referencing: (String dir, String symbol) => switch (symbol) {
          'OldDialog' => <String>['packages/p/test/dialog_test.dart'],
          'OldCard' => <String>['packages/p/test/card_test.dart'],
          _ => <String>[],
        },
      );
      expect(issues, hasLength(2));
      expect(
        issues.where((String i) => i.contains('`OldDialog`')),
        hasLength(1),
      );
      expect(
        issues.where(
          (String i) =>
              i.contains('`OldCard`') &&
              i.contains('packages/p/test/card_test.dart'),
        ),
        hasLength(1),
      );
    });

    test('the callback gets the step package dir and the deleted symbol', () {
      final List<(String, String)> seen = <(String, String)>[];
      existingTestIssues(
        _newWs(),
        _stepOf(),
        referencing: (String dir, String symbol) {
          seen.add((dir, symbol));
          return <String>[];
        },
      );
      expect(seen, <(String, String)>[('packages/p', 'OldDialog')]);
    });

    test('a Move bullet, a deletion without a backticked name and a Delete '
        'outside Do are not checked', () {
      final List<(String, String)> seen = <(String, String)>[];
      final List<String> issues = existingTestIssues(
        _newWs(),
        _stepOf(
          doBody: '- Move `Foo` to `bar.dart`\n- Delete the old dialog\n',
        ),
        referencing: (String dir, String symbol) {
          seen.add((dir, symbol));
          return <String>['packages/p/test/any_test.dart'];
        },
      );
      expect(issues, isEmpty);
      expect(seen, isEmpty);
    });

    test(
      'Drop and Rename bullets are checked on their first backticked name',
      () {
        final List<(String, String)> seen = <(String, String)>[];
        final List<String> issues = existingTestIssues(
          _newWs(),
          _stepOf(doBody: '- Drop `OldA` table\n- Rename `OldB` to `NewB`\n'),
          referencing: (String dir, String symbol) {
            seen.add((dir, symbol));
            return <String>['packages/p/test/any_test.dart'];
          },
        );
        expect(seen, <(String, String)>[
          ('packages/p', 'OldA'),
          ('packages/p', 'OldB'),
        ]);
        expect(issues, hasLength(2));
        expect(issues[0], contains('`OldA`'));
        expect(issues[1], contains('`OldB`'));
      },
    );

    test(
      'several unlisted referencing files are reported in returned order',
      () {
        final List<String> issues = existingTestIssues(
          _newWs(),
          _stepOf(),
          referencing: (String dir, String symbol) => <String>[
            'packages/p/test/a_test.dart',
            'packages/p/test/b_test.dart',
          ],
        );
        expect(issues, <String>[
          _stillIssue(_kPath, 'packages/p/test/a_test.dart'),
          _stillIssue(_kPath, 'packages/p/test/b_test.dart'),
        ]);
      },
    );

    test('a step over several packages is not checked', () {
      final List<(String, String)> seen = <(String, String)>[];
      final List<String> issues = existingTestIssues(
        _newWs(),
        _stepOf(packages: 'p, q'),
        referencing: (String dir, String symbol) {
          seen.add((dir, symbol));
          return <String>['packages/p/test/any_test.dart'];
        },
      );
      expect(issues, isEmpty);
      expect(seen, isEmpty);
    });

    test('a step whose package is unknown is not checked', () {
      final List<(String, String)> seen = <(String, String)>[];
      final List<String> issues = existingTestIssues(
        Workspace('/w', RecordingShell(), files: MemoryFileStore()),
        _stepOf(),
        referencing: (String dir, String symbol) {
          seen.add((dir, symbol));
          return <String>['packages/p/test/any_test.dart'];
        },
      );
      expect(issues, isEmpty);
      expect(seen, isEmpty);
    });
  });
}
