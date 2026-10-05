import 'package:agentctl/src/diff_coverage.dart';
import 'package:test/test.dart';

void main() {
  test('hasCode tells bodies from declarations', () {
    expect(hasCode('abstract interface class A { void f(); }'), isFalse);
    expect(hasCode("// int f() => 1;\nconst s = 'x => y';"), isFalse);
    expect(hasCode('int f() => 1;'), isTrue);
    expect(hasCode('void f() async {}'), isTrue);
    expect(hasCode('class A { int get x { return 1; } }'), isTrue);
  });
}
