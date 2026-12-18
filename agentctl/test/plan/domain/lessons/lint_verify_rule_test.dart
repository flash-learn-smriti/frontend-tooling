import 'package:agentctl/src/plan/domain/lessons/lint_verify_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

void main() {
  List<String> issues(
    List<String> bullets, {
    List<String> verify = const <String>[],
    String? moves,
  }) {
    final String verifyYaml = verify.isEmpty
        ? ''
        : 'verify:\n${verify.map((String v) => '  - "$v"\n').join()}';
    final String source =
        '---\nid: 01-01\npackages: [p]\n'
        'files:\n  - packages/p/lib/a.dart\n'
        '${moves == null ? '' : 'moves:\n  - $moves\n'}'
        '$verifyYaml'
        '---\n# 01-01\n\n## Do\n\n'
        '${bullets.map((String b) => '- $b\n').join()}'
        "\n## Don't\n\n- y\n";
    return lintVerifyIssues(
      Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source),
    );
  }

  group('lint verify rule', () {
    test('a bullet that adds an import without a lint verify is an issue', () {
      expect(
        issues(<String>['Add an import of `b.dart` to `a.dart`']),
        orderedEquals(<dynamic>[
          allOf(
            startsWith('docs/specs/topic/chains/01-a/01-01-a.md: '),
            contains("add just lint or the package's analyze to verify:"),
          ),
        ]),
      );
    });

    test('a bullet that moves a file without a lint verify is an issue', () {
      expect(
        issues(
          <String>['Move `a.dart` under `src/`'],
          verify: <String>['dart test'],
        ),
        hasLength(1),
      );
    });

    test('a moves: field without a lint verify is an issue', () {
      expect(
        issues(<String>['Do x'], moves: 'a.dart -> b.dart'),
        orderedEquals(<dynamic>[
          contains("add just lint or the package's analyze to verify:"),
        ]),
      );
    });

    test('just lint, dart analyze or flutter analyze in verify satisfy it', () {
      for (final String command in <String>[
        'just lint',
        'cd packages/p && dart analyze',
        'cd packages/p && flutter analyze',
      ]) {
        expect(
          issues(<String>['Renames `a.dart`'], verify: <String>[command]),
          isEmpty,
          reason: command,
        );
      }
    });

    test('bullets without import or move wording are no issue', () {
      expect(issues(<String>['Add `Foo.bar()` to `a.dart`']), isEmpty);
    });

    test('wording matches case-insensitively on whole words only', () {
      expect(issues(<String>['IMPORTS the helper']), hasLength(1));
      expect(issues(<String>['Make it important and removed']), isEmpty);
    });
  });
}
