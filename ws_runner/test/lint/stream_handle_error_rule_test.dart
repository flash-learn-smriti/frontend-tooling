import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kDataPath = 'packages/feature_a/lib/src/data/a_dao.dart';
const String kMessage =
    '`.handleError` on a stream DAO; use `StreamTransformer.fromHandlers`';

void main() {
  group('StreamHandleErrorRule identity', () {
    test('has the rule id, guide and covers', () {
      const StreamHandleErrorRule rule = StreamHandleErrorRule();
      expect(rule.id, 'smriti/stream-handle-error');
      expect(rule.guide, 'docs/guides/error_handling.md#Lint rules');
      expect(rule.covers, contains('.handleError('));
    });

    test('appears in the default lint rules', () {
      expect(
        defaultLintRules().map((LintRule r) => r.id),
        contains('smriti/stream-handle-error'),
      );
    });

    test('applies to data layer lib sources only', () {
      const StreamHandleErrorRule rule = StreamHandleErrorRule();
      expect(rule.appliesTo(kDataPath), isTrue);
      expect(
        rule.appliesTo('packages/feature_a/lib/src/domain/a_usecase.dart'),
        isFalse,
      );
      expect(rule.appliesTo('packages/feature_a/test/a_test.dart'), isFalse);
    });
  });

  group('StreamHandleErrorRule flags', () {
    test('handleError on a stream variable, with the message', () {
      expect(
        violationMessages(
          const StreamHandleErrorRule(),
          'Stream<int> f(Stream<int> stream) => stream.handleError(log);\n',
          path: kDataPath,
        ),
        <String>['1 $kMessage'],
      );
    });

    test('handleError chained on a watch call', () {
      expect(
        violationLines(
          const StreamHandleErrorRule(),
          'Stream<int> f() {\n'
          '  return select(t).watch().handleError(log);\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[2],
      );
    });
  });

  group('StreamHandleErrorRule allows', () {
    test(
      'the handleError named argument of StreamTransformer.fromHandlers',
      () {
        expect(
          violationLines(
            const StreamHandleErrorRule(),
            'Stream<int> f(Stream<int> s) => s.transform(\n'
            '  StreamTransformer<int, int>.fromHandlers(\n'
            '    handleError: (e, st, sink) => sink.addError(e, st),\n'
            '  ),\n'
            ');\n',
            path: kDataPath,
          ),
          isEmpty,
        );
      },
    );
  });
}
