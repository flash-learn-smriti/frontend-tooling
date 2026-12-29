import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kMessage =
    '`throw TimeoutException` in a test matches a gate failure pattern; throw a '
    'neutrally named test-only class';

List<int> _lines(String body, {String path = kTestPath}) => violationLines(
  const GatePatternExceptionRule(),
  'void f() {\n$body\n}\n',
  path: path,
);

void main() {
  group('GatePatternExceptionRule identity', () {
    test('has the rule id, guide and covers', () {
      const GatePatternExceptionRule rule = GatePatternExceptionRule();
      expect(rule.id, 'smriti/gate-pattern-exception');
      expect(rule.guide, 'docs/guides/testing.md#Lint rules');
      expect(rule.covers, <String>[
        'smriti/gate-pattern-exception',
        'TimeoutException',
      ]);
    });

    test('applies to test and integration_test sources only', () {
      const GatePatternExceptionRule rule = GatePatternExceptionRule();
      expect(rule.appliesTo('packages/foo/test/a_test.dart'), isTrue);
      expect(rule.appliesTo('apps/smriti/integration_test/flow.dart'), isTrue);
      expect(rule.appliesTo('packages/foo/lib/a.dart'), isFalse);
    });

    test('exposes the gate pattern exception names', () {
      expect(gatePatternExceptions, <String>{
        'TimeoutException',
        'TestFailure',
        'LateInitializationError',
        'ProviderNotFoundException',
      });
    });
  });

  group('GatePatternExceptionRule flagged', () {
    test('flags throw TimeoutException with one argument', () {
      expect(_lines("  throw TimeoutException('x');"), <int>[2]);
    });

    test('flags throw TimeoutException with two arguments', () {
      expect(_lines("  throw TimeoutException('x', d);"), <int>[2]);
    });

    test('flags throw const TestFailure', () {
      expect(_lines("  throw const TestFailure('x');"), <int>[2]);
    });

    test(
      'flags throw LateInitializationError and ProviderNotFoundException',
      () {
        expect(
          _lines(
            "  throw LateInitializationError('x');\n"
            '  throw ProviderNotFoundException(a, b);',
          ),
          <int>[2, 3],
        );
      },
    );

    test('flags a throw in an integration_test source', () {
      expect(
        _lines(
          "  throw TimeoutException('x');",
          path: 'apps/smriti/integration_test/flow.dart',
        ),
        <int>[2],
      );
    });

    test('reports the rule message', () {
      expect(
        violationMessages(
          const GatePatternExceptionRule(),
          "void f() {\n  throw TimeoutException('x');\n}\n",
        ),
        <String>['2 $kMessage'],
      );
    });
  });

  group('GatePatternExceptionRule not flagged', () {
    test('ignores thenThrow with a TimeoutException', () {
      expect(
        _lines("  when(m.f()).thenThrow(TimeoutException('x'));"),
        isEmpty,
      );
    });

    test('ignores throwsA isA TimeoutException', () {
      expect(_lines('  expect(f, throwsA(isA<TimeoutException>()));'), isEmpty);
    });

    test('ignores constructing one without throw', () {
      expect(_lines("  final e = TimeoutException('x');"), isEmpty);
    });

    test('ignores a neutrally named test-only class', () {
      expect(_lines('  throw _GateTimeout();'), isEmpty);
    });

    test('ignores throw StateError', () {
      expect(_lines("  throw StateError('x');"), isEmpty);
    });

    test('is suppressed by a lint-allow comment', () {
      expect(
        _lines(
          '  // lint-allow: smriti/gate-pattern-exception — reason\n'
          "  throw TimeoutException('x');",
        ),
        isEmpty,
      );
    });

    test('ignores a lib source', () {
      expect(
        _lines(
          "  throw TimeoutException('x');",
          path: 'packages/foo/lib/a.dart',
        ),
        isEmpty,
      );
    });
  });
}
