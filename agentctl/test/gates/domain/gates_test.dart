import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

void main() {
  group('reportEvidence', () {
    test('a string entry shows its last lines with a tail marker', () {
      final String out = reportEvidence(<String, Object?>{
        'log': <String>['a', 'b', 'c', 'd'].join('\n'),
      }, perEntry: 2);
      expect(out, '# log (tail)\nc\nd');
    });

    test('blank lines are dropped before the tail is taken', () {
      final String out = reportEvidence(<String, Object?>{
        'log': 'one\n\n   \ntwo\nthree\n',
      }, perEntry: 2);
      expect(out, '# log (tail)\ntwo\nthree');
    });

    test('an entry with no non-blank lines is skipped entirely', () {
      final String out = reportEvidence(<String, Object?>{
        'blank': '  \n\n',
        'kept': 'value',
      });
      expect(out, '# kept\nvalue');
    });

    test('a non-string entry is shown as indented JSON', () {
      final String out = reportEvidence(<String, Object?>{
        'data': <String, Object?>{'a': 1},
      });
      expect(out, '# data\n{\n "a": 1\n}');
    });

    test('a line over 200 characters is cut to 199 and an ellipsis', () {
      final String long = 'x' * 250;
      final List<String> lines = reportEvidence(<String, Object?>{'k': long})
          .split('\n');
      expect(lines, hasLength(2));
      expect(lines[1], '${'x' * 199}…');
    });

    test('a line of exactly 200 characters is kept whole', () {
      final String exact = 'y' * 200;
      expect(reportEvidence(<String, Object?>{'k': exact}), '# k\n$exact');
    });

    test('output stops at maxLines even when entries remain', () {
      final String out = reportEvidence(<String, Object?>{
        'first': 'a1\na2',
        'second': 'b1\nb2',
        'third': 'c1',
      }, maxLines: 3);
      expect(out, '# first\na1\na2');
    });
  });

  group('gateOutcomeOf', () {
    test('the last JSON object line is the verdict', () {
      final GateOutcome o = gateOutcomeOf(
        const ProcResult(
          1,
          '{"ok":true}\nnoise\n{"ok":false,"summary":"s"}\n',
          '',
        ),
      );
      expect(o.json, <String, Object?>{'ok': false, 'summary': 's'});
      expect(o.exitCode, 1);
      expect(o.raw, '{"ok":true}\nnoise\n{"ok":false,"summary":"s"}\n');
    });

    test('a malformed JSON line is skipped in favour of an earlier one', () {
      final GateOutcome o = gateOutcomeOf(
        const ProcResult(0, '{"ok":true}\n{broken\n', ''),
      );
      expect(o.json, <String, Object?>{'ok': true});
    });

    test('no JSON line gives an empty verdict', () {
      final GateOutcome o = gateOutcomeOf(
        const ProcResult(2, 'just text\n', 'err'),
      );
      expect(o.json, isEmpty);
      expect(o.raw, 'just text\n\nerr');
    });
  });

  group('GateOutcome', () {
    test('summary falls back from summary to error to the raw tail', () {
      expect(
        GateOutcome(1, <String, Object?>{
          'summary': 'S',
          'error': 'E',
        }, '').summary,
        'S',
      );
      expect(GateOutcome(1, <String, Object?>{'error': 'E'}, '').summary, 'E');
      expect(GateOutcome(1, <String, Object?>{}, 'l1\nl2').summary, 'l1\nl2');
    });

    test('failedOnDiff is true when any diff-scope list is non-empty', () {
      expect(
        GateOutcome(1, <String, Object?>{
          'stub_drift': <String>['x'],
        }, '').failedOnDiff,
        isTrue,
      );
      expect(
        GateOutcome(1, <String, Object?>{
          'outside_tests': <String>[],
        }, '').failedOnDiff,
        isFalse,
      );
      expect(
        GateOutcome(1, <String, Object?>{'failing_tests': 2}, '').failedOnDiff,
        isFalse,
      );
    });

    test('broken is any non-zero exit other than 1; timedOut is 124', () {
      expect(GateOutcome(2, <String, Object?>{}, '').broken, isTrue);
      expect(GateOutcome(1, <String, Object?>{}, '').broken, isFalse);
      expect(GateOutcome(0, <String, Object?>{}, '').broken, isFalse);
      expect(GateOutcome(124, <String, Object?>{}, '').timedOut, isTrue);
      expect(GateOutcome(1, <String, Object?>{}, '').timedOut, isFalse);
    });

    test('failingErrors lists each entry as text, in order', () {
      expect(
        GateOutcome(1, <String, Object?>{
          'failing_errors': <Object?>['first', 3],
        }, '').failingErrors,
        <String>['first', '3'],
      );
      expect(GateOutcome(1, <String, Object?>{}, '').failingErrors, isEmpty);
    });

    test('fingerprint ignores volatile keys and key order', () {
      GateOutcome o(Map<String, Object?> json) => GateOutcome(1, json, '');
      expect(
        o(<String, Object?>{
          'a': 1,
          'b': <String, Object?>{'y': 2, 'x': 1},
        }).fingerprint,
        o(<String, Object?>{
          'report': 'r1',
          'b': <String, Object?>{'x': 1, 'y': 2},
          'a': 1,
        }).fingerprint,
      );
      expect(
        o(<String, Object?>{'a': 1}).fingerprint,
        isNot(o(<String, Object?>{'a': 2}).fingerprint),
      );
    });

    test('feedback is indented JSON without the gate key', () {
      final GateOutcome o = GateOutcome(1, <String, Object?>{
        'gate': 'chain-gate',
        'ok': false,
      }, '');
      expect(o.feedback, '{\n  "ok": false\n}');
    });
  });
}
