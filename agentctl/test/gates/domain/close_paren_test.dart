import 'package:agentctl/src/gates/domain/close_paren.dart';
import 'package:test/test.dart';

void main() {
  test('a nested call closes at its own parenthesis', () {
    const String s = 'f(a(b), c)';
    expect(closeParen(s, 1), 9);
    expect(closeParen(s, 3), 5);
  });

  test('an unclosed call returns the last index', () {
    const String s = 'f(a(b)';
    expect(closeParen(s, 1), 5);
  });

  test('an open index that is not a parenthesis scans to its match', () {
    expect(closeParen('x(y)', 0), 3);
    expect(closeParen('abc', 0), 2);
  });
}
