import 'package:agentctl/src/plan/domain/lessons/do_paths_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

void main() {
  Step stepOf({String front = '', String doBody = '- x\n'}) {
    final String source =
        '---\nid: 01-01\npackages: [p]\n'
        'files:\n  - packages/p/lib/src/a.dart\n'
        'read:\n  - packages/p/lib/src/r.dart#Heading\n'
        'tests:\n  - file: packages/p/test/a_test.dart\n    cases:\n'
        '      - "case"\n'
        '$front'
        "---\n# 01-01\n\n## Do\n\n$doBody\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  group('doPathIssues', () {
    test('a Do path missing from every declared list is an issue', () {
      final List<String> issues = doPathIssues(
        stepOf(doBody: '- Edit `lib/src/foo.dart` to add x\n'),
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'Do names `lib/src/foo.dart`, which is not in files:, read: or '
          'tests:',
        ),
      );
      expect(issues.single, startsWith('docs/specs/topic/chains/01-a/'));
    });

    test('a full path in files:, read: (heading stripped) or tests: is '
        'declared', () {
      expect(
        doPathIssues(
          stepOf(
            doBody:
                '- Edit `packages/p/lib/src/a.dart`, see '
                '`packages/p/lib/src/r.dart` and '
                '`packages/p/test/a_test.dart`\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a bare file name or path suffix of a declared path is declared', () {
      expect(
        doPathIssues(
          stepOf(
            doBody: '- Edit `a.dart` and `src/r.dart` and `a_test.dart`\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a token that only ends like a declared name is not a suffix', () {
      expect(doPathIssues(stepOf(doBody: '- Edit `ra.dart`\n')), hasLength(1));
    });

    test('exemplar:, goldens: and bench: paths are declared', () {
      expect(
        doPathIssues(
          stepOf(
            front:
                'exemplar: packages/p/test/ex_test.dart\n'
                'goldens:\n  - packages/p/test/goldens/g_golden_test.dart\n'
                'bench:\n  - packages/p/benchmark/b_benchmark.dart\n',
            doBody:
                '- Copy `ex_test.dart`, `g_golden_test.dart` and '
                '`b_benchmark.dart`\n',
          ),
        ),
        isEmpty,
      );
    });

    test('generated names and non-dart tokens are exempt, one issue per '
        'undeclared token', () {
      final List<String> issues = doPathIssues(
        stepOf(
          doBody:
              '- Run codegen for `a.g.dart`, `a.freezed.dart`, `a.gr.dart`, '
              '`a.config.dart`, `a.mocks.dart` and `notes.md`\n'
              '- Add `x.dart` and `y.dart`\n',
        ),
      );
      expect(issues, hasLength(2));
      expect(issues[0], contains('`x.dart`'));
      expect(issues[1], contains('`y.dart`'));
    });

    test('only lines that start with "- " are read, so * bullets, indented '
        'bullets and plain lines are ignored', () {
      expect(
        doPathIssues(
          stepOf(
            doBody:
                '* Edit `lib/src/foo.dart`\n'
                '  - Edit `lib/src/bar.dart`\n'
                'Edit `lib/src/baz.dart`\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a token with a space inside its backticks is not a path', () {
      expect(doPathIssues(stepOf(doBody: '- Edit `my file.dart`\n')), isEmpty);
    });

    test('a step without a Do section has no Do paths to check', () {
      final Step step = Step.parse(
        'docs/specs/topic/chains/01-a/01-01-a.md',
        "---\nid: 01-01\npackages: [p]\n---\n# 01-01\n\n## Don't\n\n"
            '- Edit `lib/src/foo.dart`\n',
      );
      expect(doPathIssues(step), isEmpty);
    });
  });
}
