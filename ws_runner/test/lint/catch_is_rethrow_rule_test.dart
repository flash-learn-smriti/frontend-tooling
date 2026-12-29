import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kLibPath = 'packages/feature_a/lib/src/data/a_repository.dart';
const String kMessage =
    '`on Object` plus an `is` check and `rethrow`; catch the specific type with `on T`';

void main() {
  group('CatchIsRethrowRule identity', () {
    test('has the rule id, guide and covers', () {
      const CatchIsRethrowRule rule = CatchIsRethrowRule();
      expect(rule.id, 'smriti/catch-is-rethrow');
      expect(rule.guide, 'docs/guides/error_handling.md#Lint rules');
      expect(rule.covers, contains('is check and rethrow'));
    });

    test('appears in the default lint rules', () {
      expect(
        defaultLintRules().map((LintRule r) => r.id),
        contains('smriti/catch-is-rethrow'),
      );
    });

    test('applies to lib sources only', () {
      const CatchIsRethrowRule rule = CatchIsRethrowRule();
      expect(rule.appliesTo(kLibPath), isTrue);
      expect(rule.appliesTo('packages/feature_a/test/a_test.dart'), isFalse);
    });
  });

  group('CatchIsRethrowRule flags', () {
    test('on Object catch with an is check and rethrow, with the message', () {
      expect(
        violationMessages(
          const CatchIsRethrowRule(),
          'void f() {\n'
          '  try {\n'
          '    g();\n'
          '  } on Object catch (e) {\n'
          '    if (e is FooError) return;\n'
          '    rethrow;\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        <String>['4 $kMessage'],
      );
    });

    test('a bare catch with an is check and rethrow', () {
      expect(
        violationLines(
          const CatchIsRethrowRule(),
          'void f() {\n'
          '  try {\n'
          '    g();\n'
          '  } catch (e) {\n'
          '    if (e is FooError) return;\n'
          '    rethrow;\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        <int>[4],
      );
    });

    test('an is! check with rethrow', () {
      expect(
        violationLines(
          const CatchIsRethrowRule(),
          'void f() {\n'
          '  try {\n'
          '    g();\n'
          '  } on Object catch (e) {\n'
          '    if (e is! FooError) rethrow;\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        <int>[4],
      );
    });
  });

  group('CatchIsRethrowRule allows', () {
    test('a specific on T catch that rethrows', () {
      expect(
        violationLines(
          const CatchIsRethrowRule(),
          'void f() {\n'
          '  try {\n'
          '    g();\n'
          '  } on FooError catch (e) {\n'
          '    log(e);\n'
          '    rethrow;\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        isEmpty,
      );
    });

    test('an on Object catch with an is check and no rethrow', () {
      expect(
        violationLines(
          const CatchIsRethrowRule(),
          'Either<Failure, int> f() {\n'
          '  try {\n'
          '    return right(g());\n'
          '  } on Object catch (e) {\n'
          '    if (e is X) return left(const A());\n'
          '    return left(const B());\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        isEmpty,
      );
    });

    test('an on Object catch that rethrows without an is check', () {
      expect(
        violationLines(
          const CatchIsRethrowRule(),
          'void f() {\n'
          '  try {\n'
          '    g();\n'
          '  } on Object catch (e) {\n'
          '    log(e);\n'
          '    rethrow;\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        isEmpty,
      );
    });

    test('an is check on another variable', () {
      expect(
        violationLines(
          const CatchIsRethrowRule(),
          'void f(Object other) {\n'
          '  try {\n'
          '    g();\n'
          '  } on Object catch (e) {\n'
          '    if (other is FooError) return;\n'
          '    rethrow;\n'
          '  }\n'
          '}\n',
          path: kLibPath,
        ),
        isEmpty,
      );
    });
  });
}
