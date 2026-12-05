import 'package:agentctl/src/plan/domain/lessons/test_writer_docs_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

void main() {
  Step stepOf({required String doBullets, bool withTests = true}) {
    final String tests = withTests
        ? 'tests:\n  - file: packages/p/test/a_test.dart\n    cases:\n'
              '      - "a case"\n'
        : '';
    final String source =
        '---\nid: 01-01\npackages: [p]\n'
        'files:\n  - packages/p/lib/a.dart\n'
        '$tests'
        "---\n# 01-01\n\n## Do\n\n$doBullets\n\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  group('testWriterDocIssues', () {
    test('a backticked AGENTS.md in a step with tests is an issue', () {
      final List<String> issues = testWriterDocIssues(
        stepOf(doBullets: '- Update `AGENTS.md` with the new export'),
      );
      expect(
        issues,
        orderedEquals(<dynamic>[
          allOf(
            contains('docs/specs/topic/chains/01-a/01-01-a.md: '),
            contains('AGENTS.md'),
            contains('a test-writer step cannot edit docs'),
          ),
        ]),
      );
    });

    test('a bare docs path in a step with tests is an issue', () {
      final List<String> issues = testWriterDocIssues(
        stepOf(doBullets: '- Describe it in docs/guides/x.md afterwards'),
      );
      expect(issues, hasLength(1));
      expect(issues.single, contains('docs/guides/x.md'));
      expect(issues.single, contains('a test-writer step cannot edit docs'));
    });

    test('a doc named twice is reported once', () {
      final List<String> issues = testWriterDocIssues(
        stepOf(
          doBullets:
              '- Edit `AGENTS.md` first\n- Then re-read `AGENTS.md` again',
        ),
      );
      expect(issues, hasLength(1));
    });

    test('two different docs are two issues', () {
      final List<String> issues = testWriterDocIssues(
        stepOf(doBullets: '- Edit `AGENTS.md`\n- Edit `docs/guides/x.md`'),
      );
      expect(issues, hasLength(2));
      expect(issues.first, contains('AGENTS.md'));
      expect(issues.last, contains('docs/guides/x.md'));
    });

    test('a step without tests may name a doc', () {
      expect(
        testWriterDocIssues(
          stepOf(doBullets: '- Update `AGENTS.md`', withTests: false),
        ),
        isEmpty,
      );
    });

    test('a step with tests that names only dart files has no issue', () {
      expect(
        testWriterDocIssues(stepOf(doBullets: '- Add `lib/a.dart` logic')),
        isEmpty,
      );
    });
  });
}
