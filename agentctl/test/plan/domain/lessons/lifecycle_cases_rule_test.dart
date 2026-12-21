import 'package:agentctl/src/plan/domain/lessons/lifecycle_cases_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

void main() {
  Step stepOf(String stubs, List<String> cases) {
    final String stubsLine = stubs.isEmpty ? '' : 'stubs: "$stubs"\n';
    final String source =
        '---\nid: 01-01\npackages: [p]\n'
        'files:\n  - packages/p/lib/a.dart\n'
        '$stubsLine'
        'tests:\n  - file: packages/p/test/a_test.dart\n    cases:\n'
        '${<String>[for (final String c in cases) '      - "$c"\n'].join()}'
        "---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  const List<String> full = <String>[
    'a call after close() fails fast',
    'close() while a call is in flight completes it',
    'a second concurrent start is rejected',
  ];

  group('lifecycleCaseIssues', () {
    test('a step whose stubs declare no teardown has no issue', () {
      expect(
        lifecycleCaseIssues(stepOf('class A { void start(); }', <String>['x'])),
        isEmpty,
      );
    });

    test('a step with no stubs has no issue', () {
      expect(lifecycleCaseIssues(stepOf('', <String>['x'])), isEmpty);
    });

    test('stubs declaring close() with all three examples have no issue', () {
      expect(
        lifecycleCaseIssues(stepOf('class A { void close(); }', full)),
        isEmpty,
      );
    });

    test('stubs declaring close() with no lifecycle cases name every missing '
        'group', () {
      final List<String> issues = lifecycleCaseIssues(
        stepOf('class A { void close(); }', <String>['it starts']),
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'stubs declare close(), so the cases need lifecycle examples:',
        ),
      );
      expect(issues.single, contains('a call after close'));
      expect(issues.single, contains('close while a call is in flight'));
      expect(issues.single, contains('a second concurrent start'));
      expect(
        issues.single,
        startsWith('docs/specs/topic/chains/01-a/01-01-a.md: '),
      );
    });

    test('only the missing group is named', () {
      final List<String> issues = lifecycleCaseIssues(
        stepOf('class A { void close(); }', <String>[full[0], full[1]]),
      );
      expect(issues, hasLength(1));
      expect(issues.single, contains('a second concurrent start'));
      expect(issues.single, isNot(contains('a call after close')));
      expect(issues.single, isNot(contains('in flight,')));
    });

    test('a dispose() stub names dispose in the message and matches case '
        'insensitively', () {
      final List<String> issues = lifecycleCaseIssues(
        stepOf('class A { void dispose(); }', <String>[
          'A Call AFTER dispose() fails',
          'Dispose while a call is IN FLIGHT',
        ]),
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'stubs declare dispose(), so the cases need lifecycle examples:',
        ),
      );
      expect(issues.single, contains('a second concurrent start'));
    });
  });
}
