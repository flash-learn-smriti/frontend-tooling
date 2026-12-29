import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kDataPath = 'packages/feature_a/lib/src/data/a_repository.dart';
const String kMessage =
    'maps a Left to null; return the `Either` (or a typed fallback) instead';

void main() {
  group('LeftToNullRule identity', () {
    test('has the rule id, guide and covers', () {
      const LeftToNullRule rule = LeftToNullRule();
      expect(rule.id, 'smriti/left-to-null');
      expect(rule.guide, 'docs/guides/error_handling.md#Lint rules');
      expect(rule.covers, contains('Left into null'));
    });

    test('appears in the default lint rules', () {
      expect(
        defaultLintRules().map((LintRule r) => r.id),
        contains('smriti/left-to-null'),
      );
    });

    test('applies to data layer lib sources only', () {
      const LeftToNullRule rule = LeftToNullRule();
      expect(rule.appliesTo(kDataPath), isTrue);
      expect(
        rule.appliesTo('packages/feature_a/lib/src/domain/a_usecase.dart'),
        isFalse,
      );
      expect(rule.appliesTo('packages/feature_a/test/a_test.dart'), isFalse);
    });
  });

  group('LeftToNullRule flags', () {
    test('fold with an underscore arrow returning null, with the message', () {
      expect(
        violationMessages(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) => e.fold((_) => null, (r) => r);\n',
          path: kDataPath,
        ),
        <String>['1 $kMessage'],
      );
    });

    test('fold with a named parameter arrow returning null', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) => e.fold((l) => null, (r) => r);\n',
          path: kDataPath,
        ),
        <int>[1],
      );
    });

    test('fold with a block body returning null', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) {\n'
          '  return e.fold((_) {\n'
          '    return null;\n'
          '  }, (r) => r);\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[2],
      );
    });

    test('getOrElse with a function returning null', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) => e.getOrElse((_) => null);\n',
          path: kDataPath,
        ),
        <int>[1],
      );
    });
  });

  group('LeftToNullRule allows', () {
    test('fold that returns the Either from the left branch', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'Either<Failure, int> f(Either<Failure, int> e) =>\n'
          '    e.fold((f) => left(f), (r) => right(r));\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('fold that returns a typed fallback from the left branch', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int f(Either<Failure, int> e) => e.fold((_) => 0, (r) => r);\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('fold where only the second argument returns null', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) => e.fold((l) => 1, (_) => null);\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('getOrElse with no arguments', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) => e.getOrElse();\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a method other than fold or getOrElse that returns null', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) =>\n'
          '    e.map((_) => null).fold(() => 0, (r) => r);\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('fold whose left argument is a named function, not a literal', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e, int? Function(Failure) g) =>\n'
          '    e.fold(g, (r) => r);\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('block body with a null return after another statement', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) {\n'
          '  return e.fold((_) {\n'
          '    print(1);\n'
          '    return null;\n'
          '  }, (r) => r);\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('block body returning a non-null value', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) {\n'
          '  return e.fold((_) {\n'
          '    return 0;\n'
          '  }, (r) => r);\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('reports every flagged call, in source order', () {
      expect(
        violationLines(
          const LeftToNullRule(),
          'int? f(Either<Failure, int> e) => e.fold((_) => null, (r) => r);\n'
          'int? g(Either<Failure, int> e) => e.getOrElse((_) => null);\n',
          path: kDataPath,
        ),
        <int>[1, 2],
      );
    });
  });
}
