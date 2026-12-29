import 'dart:math';

import 'package:agentctl/src/plan/domain/changed_lines.dart';
import 'package:test/test.dart';

void main() {
  test('identical texts change 0 lines (A10)', () {
    expect(changedLines('a\nb\nc', 'a\nb\nc'), 0);
  });

  test('one replaced line changes 2 lines (A10)', () {
    expect(changedLines('a\nb\nc', 'a\nx\nc'), 2);
  });

  test('three appended lines change 3 lines (A10)', () {
    expect(changedLines('a\nb\nc', 'a\nb\nc\nd\ne\nf'), 3);
  });

  test('a 5-line text against an empty one changes 5 lines (A10)', () {
    const String text = 'a\nb\nc\nd\ne';
    expect(changedLines(text, ''), 5);
    expect(changedLines('', text), 5);
  });

  test('two swapped lines change 2 lines (A10)', () {
    expect(changedLines('a\nb', 'b\na'), 2);
  });

  test('two empty texts change 0 lines (A10)', () {
    expect(changedLines('', ''), 0);
  });

  test('one deleted line changes 1 line (A10)', () {
    expect(changedLines('a\nb\nc', 'a\nc'), 1);
  });

  test('a trailing newline does not add a line (A10)', () {
    expect(changedLines('a\nb\n', 'a\nb'), 0);
  });

  test('CRLF line endings count like LF (A10)', () {
    expect(changedLines('a\r\nb', 'a\nb'), 0);
  });

  test('a blank line counts as a line (A10)', () {
    expect(changedLines('a\n\nb', 'a\nb'), 1);
  });

  test('an extra copy of a repeated line changes 1 line (A10)', () {
    expect(changedLines('a\na', 'a'), 1);
  });

  test(
    'a moved line counts the lines outside the longest common run (A10)',
    () {
      expect(changedLines('a\nb\nc', 'c\na\nb'), 2);
    },
  );

  test('seeded random pairs: count is symmetric, 0 against itself, at most both sizes summed (A10)', () {
    final Random random = Random(7);
    List<String> lines() => List<String>.generate(
      random.nextInt(13),
      (_) => 'abcd'[random.nextInt(4)],
    );
    for (int i = 0; i < 200; i++) {
      final List<String> a = lines();
      final List<String> b = lines();
      final String x = a.join('\n');
      final String y = b.join('\n');
      final int n = changedLines(x, y);
      expect(n, changedLines(y, x));
      expect(changedLines(x, x), 0);
      expect(n, lessThanOrEqualTo(a.length + b.length));
    }
  });
}
