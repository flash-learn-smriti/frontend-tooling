import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:test/test.dart';

void main() {
  test('hasCode tells bodies from declarations', () {
    expect(hasCode('abstract interface class A { void f(); }'), isFalse);
    expect(hasCode("// int f() => 1;\nconst s = 'x => y';"), isFalse);
    expect(hasCode('int f() => 1;'), isTrue);
    expect(hasCode('void f() async {}'), isTrue);
    expect(hasCode('class A { int get x { return 1; } }'), isTrue);
  });

  test('webOnly spots files only a browser can load', () {
    expect(webOnly("import 'dart:js_interop';\nvoid f() {}"), isTrue);
    expect(webOnly('import "package:web/web.dart" as web;'), isTrue);
    expect(webOnly("import 'dart:io';\nvoid f() {}"), isFalse);
    expect(webOnly("// import 'dart:js_interop';\nvoid f() {}"), isFalse);
  });
}
