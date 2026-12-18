import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/probe_verdict.dart';
import 'package:test/test.dart';

const String _kGetItError =
    'Bad state: GetIt: Object/factory with type FetchDeck is not registered inside GetIt.';
const String _kStreamError = 'Stream has already been listened to.';
const String _kMismatch = 'Expected: <1>\n  Actual: <2>\n';

TestOutcome _outcome(String name, List<String> errors) =>
    TestOutcome(name, 'test/foo_test.dart')
      ..result = 'failure'
      ..errors.addAll(errors);

void main() {
  group('probeWrongReason', () {
    test('a probe case whose only error is test-side is a wrong_reason', () {
      final Map<String, String>? verdict = probeWrongReason(
        'answers 42',
        <TestOutcome>[
          _outcome('answers 42', <String>[_kGetItError]),
        ],
      );
      expect(verdict, isNotNull);
      expect(verdict!['case'], 'answers 42');
      expect(verdict['kind'], 'harness');
      expect(verdict['error'], contains('is not registered inside GetIt'));
      expect(verdict['hint'], 'register it in setUp');
    });

    test('a case whose every error is test-side is a wrong_reason, with the '
        'first error as the reported error', () {
      final Map<String, String>? verdict = probeWrongReason(
        'answers 42',
        <TestOutcome>[
          _outcome('answers 42', <String>[_kGetItError, _kStreamError]),
        ],
      );
      expect(verdict, isNotNull);
      expect(verdict!['kind'], 'harness');
      expect(verdict['error'], contains('is not registered inside GetIt'));
      expect(verdict['hint'], 'register it in setUp');
    });

    test('a case with a plain Expected/Actual mismatch is ignored', () {
      expect(
        probeWrongReason('answers 42', <TestOutcome>[
          _outcome('answers 42', <String>[_kMismatch]),
        ]),
        isNull,
      );
    });

    test('a case that dies at the tdd stub is ignored', () {
      expect(
        probeWrongReason('answers 42', <TestOutcome>[
          _outcome('answers 42', <String>["UnimplementedError('tdd-stub')"]),
        ]),
        isNull,
      );
    });

    test('a case with an unrecognised error is ignored', () {
      expect(
        probeWrongReason('answers 42', <TestOutcome>[
          _outcome('answers 42', <String>['Something odd happened.']),
        ]),
        isNull,
      );
    });

    test('a case with no errors is ignored', () {
      expect(
        probeWrongReason('answers 42', <TestOutcome>[
          _outcome('answers 42', <String>[]),
        ]),
        isNull,
      );
    });

    test('no hits is ignored', () {
      expect(probeWrongReason('answers 42', <TestOutcome>[]), isNull);
    });

    test('looks at every error: a test-side first error followed by a plain '
        'mismatch is ignored', () {
      expect(
        probeWrongReason('answers 42', <TestOutcome>[
          _outcome('answers 42', <String>[_kGetItError, _kMismatch]),
        ]),
        isNull,
      );
    });

    test('looks at every error: a plain mismatch first and a test-side error '
        'second is ignored', () {
      expect(
        probeWrongReason('answers 42', <TestOutcome>[
          _outcome('answers 42', <String>[_kMismatch, _kGetItError]),
        ]),
        isNull,
      );
    });

    test('takes the test-side hit when the case has several hits', () {
      final Map<String, String>? verdict = probeWrongReason(
        'answers 42',
        <TestOutcome>[
          _outcome('answers 42', <String>[_kMismatch]),
          _outcome('answers 42', <String>[_kStreamError]),
        ],
      );
      expect(verdict, isNotNull);
      expect(verdict!['case'], 'answers 42');
      expect(verdict['kind'], 'harness');
      expect(verdict['error'], contains('Stream has already been listened to'));
      expect(
        verdict['hint'],
        'listen to the stream once, or make it a '
        'broadcast stream',
      );
    });
  });
}
