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
    const text = 'a\nb\nc\nd\ne';
    expect(changedLines(text, ''), 5);
    expect(changedLines('', text), 5);
  });

  test('two swapped lines change 2 lines (A10)', () {
    expect(changedLines('a\nb', 'b\na'), 2);
  });

  test('over 200 seeded random pairs the count is symmetric, 0 against '
      'itself and at most both line counts summed (A10)', () {
    final random = Random(7);
    List<String> lines() =>
        List.generate(random.nextInt(13), (_) => 'abcd'[random.nextInt(4)]);
    for (var i = 0; i < 200; i++) {
      final a = lines();
      final b = lines();
      final x = a.join('\n');
      final y = b.join('\n');
      final n = changedLines(x, y);
      expect(n, changedLines(y, x));
      expect(changedLines(x, x), 0);
      expect(n, lessThanOrEqualTo(a.length + b.length));
    }
  });
}
