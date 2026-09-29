import 'package:agentctl/src/commands/coverage.dart';
import 'package:test/test.dart';

const _lcov = '''
SF:lib/src/a.dart
DA:1,1
DA:2,0
DA:3,4
end_of_record
SF:/abs/pkg/lib/src/b.dart
DA:1,0
end_of_record
''';

void main() {
  test('lcovLines counts hit and found lines for package-relative paths', () {
    final c = lcovLines(_lcov, 'lib/src/a.dart');
    expect((c.hit, c.found, c.seen), (2, 3, true));
  });

  test('lcovLines matches absolute SF paths by suffix', () {
    final c = lcovLines(_lcov, 'lib/src/b.dart');
    expect((c.hit, c.found, c.seen), (0, 1, true));
    expect(lcovLines(_lcov, 'lib/src/c.dart').seen, isFalse);
  });

  test('hasCode tells bodies from declarations', () {
    expect(hasCode('abstract interface class A { void f(); }'), isFalse);
    expect(hasCode("// int f() => 1;\nconst s = 'x => y';"), isFalse);
    expect(hasCode('int f() => 1;'), isTrue);
    expect(hasCode('void f() async {}'), isTrue);
    expect(hasCode('class A { int get x { return 1; } }'), isTrue);
  });
}
