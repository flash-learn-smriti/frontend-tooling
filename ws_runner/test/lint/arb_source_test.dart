import 'package:test/test.dart';
import 'package:ws_runner/src/lint/arb_source.dart';

ArbSource _parse(String text) => ArbSource.parse(text)!;

void main() {
  group('ArbSource.lineOf', () {
    test('returns the first line of a duplicated key', () {
      final ArbSource arb = _parse(
        '{\n  "a": "1",\n  "b": "2",\n  "a": "3"\n}\n',
      );
      expect(arb.lineOf('a'), 2);
      expect(arb.lineOf('b'), 3);
    });

    test('returns 1 for a key absent from the text', () {
      expect(_parse('{\n  "a": "1"\n}\n').lineOf('missing'), 1);
    });

    test('handles regex metacharacters in a key', () {
      final ArbSource arb = _parse(
        '{\n  "a.b": "1",\n  "aXb": "2",\n  "c+d": "3"\n}\n',
      );
      expect(arb.lineOf('a.b'), 2);
      expect(arb.lineOf('c+d'), 4);
      expect(arb.lineOf('a+b'), 1);
    });

    test('matches an indented key and tolerates spaces before the colon', () {
      final ArbSource arb = _parse('{\n\t  "a"  : "1"\n}\n');
      expect(arb.lineOf('a'), 2);
    });

    test('finds a key on the first line of a single-line file', () {
      expect(_parse('{"a": "1"}').lineOf('a'), 1);
    });

    test('does not match a key that only appears as a value', () {
      final ArbSource arb = _parse('{\n  "x": "a",\n  "a": "1"\n}\n');
      expect(arb.lineOf('a'), 3);
    });

    test('handles CRLF line endings', () {
      final ArbSource arb = _parse('{\r\n  "a": "1",\r\n  "b": "2"\r\n}\r\n');
      expect(arb.lineOf('b'), 3);
    });

    test('is stable across repeated calls', () {
      final ArbSource arb = _parse('{\n  "a": "1",\n  "b": "2"\n}\n');
      expect(arb.lineOf('b'), 3);
      expect(arb.lineOf('b'), 3);
      expect(arb.lineOf('a'), 2);
    });

    test('keys excludes @ entries and keeps file order', () {
      final ArbSource arb = _parse(
        '{\n  "@@locale": "en",\n  "b": "1",\n  "@b": {},\n  "a": "2"\n}\n',
      );
      expect(arb.keys, <String>['b', 'a']);
    });

    test('keys cannot be mutated to affect later reads', () {
      final ArbSource arb = _parse('{\n  "a": "1",\n  "b": "2"\n}\n');
      expect(
        () => arb.keys.add('c'),
        anyOf(throwsUnsupportedError, returnsNormally),
      );
      expect(
        () => arb.keys.clear(),
        anyOf(throwsUnsupportedError, returnsNormally),
      );
      expect(arb.keys, <String>['a', 'b']);
    });
  });
}
