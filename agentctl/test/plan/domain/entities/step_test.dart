import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

const String kPath = 'docs/specs/t/chains/01-a/01-01-a.md';

Step _step(String frontmatter) =>
    Step.parse(kPath, '---\n$frontmatter\n---\n# 01-01\n');

void main() {
  group('tests', () {
    test('reads each map entry with its file and its string cases, skipping '
        'entries that are not maps', () {
      final Step step = _step('''
id: 01-01
tests:
  - file: packages/p/test/a_test.dart
    cases:
      - "first"
      - 3
  - not-a-map
  - file: packages/p/test/b_test.dart
  - cases: ["orphan"]
''');
      expect(step.tests, <TestSpec>[
        const TestSpec(
          file: 'packages/p/test/a_test.dart',
          cases: <String>['first', '3'],
        ),
        const TestSpec(file: 'packages/p/test/b_test.dart', cases: <String>[]),
        const TestSpec(file: '', cases: <String>['orphan']),
      ]);
    });

    test('a cases: value that is not a list gives no cases for that entry', () {
      final Step step = _step('''
id: 01-01
tests:
  - file: packages/p/test/c_test.dart
    cases: "scalar"
''');
      expect(step.tests, <TestSpec>[
        const TestSpec(file: 'packages/p/test/c_test.dart', cases: <String>[]),
      ]);
    });

    test('is empty when tests: is missing or is not a list', () {
      expect(_step('id: 01-01').tests, isEmpty);
      expect(_step('id: 01-01\ntests: nope').tests, isEmpty);
    });
  });
}
