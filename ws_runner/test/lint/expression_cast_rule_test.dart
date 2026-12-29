import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kLibPath = 'packages/foo/lib/src/a.dart';
const String kMessage =
    'a cast to `Expression<T>` throws at runtime when the declared type '
    'differs; keep the declared type and read with `row.read<T>`';

List<int> _lines(String source, {String path = kLibPath}) =>
    violationLines(const ExpressionCastRule(), source, path: path);

void main() {
  group('ExpressionCastRule identity', () {
    test('has the rule id, guide and covers', () {
      const ExpressionCastRule rule = ExpressionCastRule();
      expect(rule.id, 'smriti/expression-cast');
      expect(rule.guide, 'docs/guides/testing.md#Lint rules');
      expect(rule.covers, <String>['smriti/expression-cast', 'as Expression<']);
    });

    test('appears in the default lint rules', () {
      expect(
        defaultLintRules().map((LintRule r) => r.id),
        contains('smriti/expression-cast'),
      );
    });
  });

  group('ExpressionCastRule applies to', () {
    const ExpressionCastRule rule = ExpressionCastRule();

    test('lib, test and integration_test sources of apps and packages', () {
      expect(rule.appliesTo('packages/foo/lib/src/a.dart'), isTrue);
      expect(rule.appliesTo('apps/smriti/lib/a.dart'), isTrue);
      expect(rule.appliesTo('packages/foo/test/a_test.dart'), isTrue);
      expect(
        rule.appliesTo('apps/smriti/integration_test/a_test.dart'),
        isTrue,
      );
    });

    test('not generated files, tool code or non-dart files', () {
      expect(rule.appliesTo('packages/foo/lib/src/a${'.g'}.dart'), isFalse);
      expect(rule.appliesTo('tool/ws_runner/lib/a.dart'), isFalse);
      expect(rule.appliesTo('packages/foo/lib/a.yaml'), isFalse);
    });
  });

  group('ExpressionCastRule flags', () {
    test('a cast to Expression<int>', () {
      expect(_lines('final a = x as Expression<int>;\n'), <int>[1]);
    });

    test('a nullable cast to Expression<DateTime>', () {
      expect(_lines('final a = x as Expression<DateTime>?;\n'), <int>[1]);
    });

    test('every cast with its line and the message', () {
      expect(
        violationMessages(
          const ExpressionCastRule(),
          'final a = x as Expression<int>;\n'
          'final b = y as Expression<String>;\n',
          path: kLibPath,
        ),
        <String>['1 $kMessage', '2 $kMessage'],
      );
    });

    test('in test sources', () {
      expect(
        _lines(
          'void main() { final a = x as Expression<int>; }\n',
          path: kTestPath,
        ),
        <int>[1],
      );
    });
  });

  group('ExpressionCastRule allows', () {
    test('a cast to Expression without type arguments', () {
      expect(_lines('final a = x as Expression;\n'), isEmpty);
    });

    test('a cast to int', () {
      expect(_lines('final a = x as int;\n'), isEmpty);
    });

    test('a cast to Column<int>', () {
      expect(_lines('final a = x as Column<int>;\n'), isEmpty);
    });

    test('row.read<int>(x)', () {
      expect(_lines('final a = row.read<int>(x);\n'), isEmpty);
    });

    test('a declared Expression<int> type without a cast', () {
      expect(_lines('final Expression<int> a = x;\n'), isEmpty);
    });
  });
}
