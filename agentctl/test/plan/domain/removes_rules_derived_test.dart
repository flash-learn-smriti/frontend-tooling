import 'dart:io';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/plan/domain/removes_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const String _kPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

const String _kOldTest = '''
import 'package:test/test.dart';

void main() {
  group('old group', () {
    test('first old case', () {});
    testWidgets('second old case', (tester) async {});
  });
  blocTest<X, Y>('third old case', build: () => X());
  goldenTest('fourth old case', fileName: 'f', builder: () => Y());
}
''';

Workspace _ws() => Workspace('/w', RecordingShell(), files: MemoryFileStore())
  ..write('packages/design/pubspec.yaml', 'name: design\nversion: 0.1.0\n')
  ..write('packages/design/test/old_test.dart', _kOldTest)
  ..write(
    'packages/design/test/other_test.dart',
    "void main() { test('other case', () {}); }\n",
  );

Step _step(String removes) => Step.parse(
  _kPath,
  '---\nid: 01-01\npackages: [design]\ntdd: strict\n$removes---\n# 01-01\n',
);

void main() {
  group('derivedRemovesTests', () {
    test('lists every case of a removes.files test file', () {
      final List<String> names = derivedRemovesTests(
        _ws(),
        _step('removes:\n  files: ["packages/design/test/old_test.dart"]\n'),
      );

      expect(names, <String>[
        'first old case',
        'second old case',
        'third old case',
        'fourth old case',
      ]);
      expect(names, isNot(contains('other case')));
    });

    test('resolves a package-relative file in a single-package step', () {
      final List<String> names = derivedRemovesTests(
        _ws(),
        _step('removes:\n  files: ["test/old_test.dart"]\n'),
      );

      expect(names, contains('first old case'));
    });

    test('keeps the names already typed under removes.tests, once each', () {
      final List<String> names = derivedRemovesTests(
        _ws(),
        _step(
          'removes:\n'
          '  tests: ["typed by hand", "first old case"]\n'
          '  files: ["packages/design/test/old_test.dart"]\n',
        ),
      );

      expect(names, contains('typed by hand'));
      expect(names.where((String n) => n == 'first old case'), hasLength(1));
    });

    test('ignores removes.files entries that are not test files', () {
      final Workspace ws = _ws()
        ..write('packages/design/lib/gone.dart', "// test('not a case')\n");

      expect(
        derivedRemovesTests(
          ws,
          _step('removes:\n  files: ["packages/design/lib/gone.dart"]\n'),
        ),
        isEmpty,
      );
    });

    test('skips a listed file that does not exist', () {
      expect(
        derivedRemovesTests(
          _ws(),
          _step(
            'removes:\n  files: ["packages/design/test/missing_test.dart"]\n',
          ),
        ),
        isEmpty,
      );
    });

    test('equals removes.tests when there is no removes.files', () {
      expect(
        derivedRemovesTests(_ws(), _step('removes:\n  tests: ["a", "b"]\n')),
        equals(<String>['a', 'b']),
      );
      expect(derivedRemovesTests(_ws(), _step('')), isEmpty);
    });
  });

  group('planner lessons', () {
    test('no longer tell the planner to list removes.tests by hand', () {
      final String text = File('../../docs/lessons/planner.md')
          .readAsStringSync();

      for (final String phrase in retiredLessonPhrases['planner']!) {
        expect(text, isNot(contains(phrase)));
      }
    }, skip: !File('../../docs/lessons/planner.md').existsSync());
  });
}
