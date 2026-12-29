import 'package:agentctl/src/plan/domain/lessons/passes_at_red_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../support/recording_shell.dart';

String _passIssue(String testCase) =>
    'docs/specs/topic/chains/01-a/01-01-a.md: case "$testCase" tests `bar`, '
    'which already exists at base: list the case in passes_at_red: if it '
    'passes before the change';

void main() {
  Workspace newWs() =>
      Workspace('/w', RecordingShell(), files: MemoryFileStore())
        ..write('packages/p/pubspec.yaml', 'name: p\n');

  Step stepOf({
    String? tdd,
    List<String> cases = const <String>[],
    List<String> passes = const <String>[],
    String packages = 'p',
  }) {
    final String source =
        '---\nid: 01-01\npackages: [$packages]\n'
        '${tdd == null ? '' : 'tdd: $tdd\n'}'
        'files:\n  - packages/p/lib/a.dart\n'
        'tests:\n  - file: packages/p/test/a_test.dart\n    cases:\n'
        '${<String>[for (final String c in cases) '      - "$c"\n'].join()}'
        '${passes.isEmpty ? '' : 'passes_at_red:\n${<String>[for (final String c in passes) '  - "$c"\n'].join()}'}'
        "---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  List<String> warningsFor(
    Step step, {
    bool Function(String, String)? atBase,
  }) => passesAtRedWarnings(
    newWs(),
    step,
    atBase: atBase ?? (String dir, String symbol) => symbol == 'bar',
  );

  group('caseSubject', () {
    test('takes the last segment of a dotted path and drops call parens', () {
      expect(caseSubject('`Foo.bar()` returns 1'), 'bar');
      expect(caseSubject('`bar()` returns 1'), 'bar');
      expect(caseSubject('`Foo.bar` returns 1'), 'bar');
    });

    test('drops type arguments', () {
      expect(caseSubject('`Foo<int>` is built'), 'Foo');
    });

    test('is null without a backticked identifier', () {
      expect(caseSubject('plain text only'), isNull);
      expect(caseSubject('`not an identifier!` here'), isNull);
    });

    test('uses the first backticked identifier', () {
      expect(caseSubject('`Foo` calls `bar()`'), 'Foo');
    });
  });

  group('passes at red', () {
    test('warns on a case whose subject already exists at base', () {
      expect(
        warningsFor(stepOf(cases: <String>['`bar` returns 1'])),
        orderedEquals(<dynamic>[
          allOf(
            startsWith('docs/specs/topic/chains/01-a/01-01-a.md: '),
            contains(
              'already exists at base: list the case in passes_at_red: if it '
              'passes before the change',
            ),
          ),
        ]),
      );
    });

    test('passes the package dir and the subject to atBase', () {
      final List<(String, String)> seen = <(String, String)>[];
      warningsFor(
        stepOf(cases: <String>['`Foo.bar()` works']),
        atBase: (String dir, String symbol) {
          seen.add((dir, symbol));
          return false;
        },
      );
      expect(seen, <(String, String)>[('packages/p', 'bar')]);
    });

    test('a case listed in passes_at_red has no warning', () {
      expect(
        warningsFor(
          stepOf(
            cases: <String>['`bar` returns 1'],
            passes: <String>['`bar` returns 1'],
          ),
        ),
        isEmpty,
      );
    });

    test(
      'a subject not at base or a case without a subject has no warning',
      () {
        expect(
          warningsFor(stepOf(cases: <String>['`baz` returns 1', 'plain'])),
          isEmpty,
        );
      },
    );

    test('each flagged case gets its own warning, in test order', () {
      expect(
        warningsFor(stepOf(cases: <String>['`bar` returns 1', '`bar` throws'])),
        <String>[_passIssue('`bar` returns 1'), _passIssue('`bar` throws')],
      );
    });

    test('only the case listed in passes_at_red is exempt', () {
      expect(
        warningsFor(
          stepOf(
            cases: <String>['`bar` returns 1', '`bar` throws'],
            passes: <String>['`bar` returns 1'],
          ),
        ),
        hasLength(1),
      );
    });

    test('a step over several packages is not checked', () {
      final List<(String, String)> seen = <(String, String)>[];
      final List<String> warnings = passesAtRedWarnings(
        newWs(),
        stepOf(packages: 'p, q', cases: <String>['`bar` returns 1']),
        atBase: (String dir, String symbol) {
          seen.add((dir, symbol));
          return true;
        },
      );
      expect(warnings, isEmpty);
      expect(seen, isEmpty);
    });

    test('a step whose package is unknown is not checked', () {
      final List<(String, String)> seen = <(String, String)>[];
      final List<String> warnings = passesAtRedWarnings(
        Workspace('/w', RecordingShell(), files: MemoryFileStore()),
        stepOf(cases: <String>['`bar` returns 1']),
        atBase: (String dir, String symbol) {
          seen.add((dir, symbol));
          return true;
        },
      );
      expect(warnings, isEmpty);
      expect(seen, isEmpty);
    });

    test('tdd none and characterize steps are skipped', () {
      for (final String tdd in <String>['none', 'characterize']) {
        expect(
          warningsFor(stepOf(tdd: tdd, cases: <String>['`bar` returns 1'])),
          isEmpty,
          reason: tdd,
        );
      }
    });
  });
}
