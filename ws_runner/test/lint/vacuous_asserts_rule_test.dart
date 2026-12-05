import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  List<int> lines(String body) =>
      violationLines(VacuousAssertsRule(), 'void main() {\n$body}\n');

  test('flags the same expression on both sides and equals of itself', () {
    expect(lines('  expect(x, x);\n  expect(a.b, equals(a.b));\n'), <int>[
      2,
      3,
    ]);
  });

  test('flags a scalar literal as the actual value', () {
    expect(lines('  expect(true, isTrue);\n  expect(1, 1 + 0);\n'), <int>[
      2,
      3,
    ]);
  });

  test(
    'flags a bare isA as the whole matcher, not inside throwsA or having',
    () {
      expect(
        lines(
          '  expect(s, isA<Loaded>());\n'
          '  expect(() => f(), throwsA(isA<E>()));\n'
          "  expect(s, isA<Loaded>().having((Loaded l) => l.n, 'n', 1));\n",
        ),
        <int>[2],
      );
    },
  );

  test('flags the same function or method called on both sides', () {
    expect(
      lines(
        '  expect(f(a), f(b));\n'
        '  expect(x.toJson(), y.toJson());\n'
        '  expect(Foo(1), Foo(2));\n',
      ),
      <int>[2, 3],
    );
  });

  test('flags DateTime.now() in an expect and a local bracketed by it', () {
    expect(
      lines(
        '  expect(t, DateTime.now());\n'
        '  final DateTime before = DateTime.now();\n'
        '  expect(t.isAfter(before), isTrue);\n',
      ),
      <int>[2, 4],
    );
  });

  test('does not follow a clock local out of its block', () {
    expect(
      lines(
        '  test("a", () { final now = DateTime.now(); f(now); });\n'
        '  test("b", () { const now = 1; expect(g(now), 2); });\n',
      ),
      isEmpty,
    );
  });

  test(
    'flags isLeft() as the only check on a result, not when unwrapped too',
    () {
      expect(
        lines(
          '  test("a", () { expect(r.isLeft(), isTrue); });\n'
          '  test("b", () { expect(r.isRight(), true); expect(r.getOrElse(() => 0), 1); });\n',
        ),
        <int>[2],
      );
    },
  );

  test('flags verify of captureException with any() as the error', () {
    expect(
      lines(
        '  verify(() => reporter.captureException(any(), stackTrace: any(named: "stackTrace")));\n'
        '  verify(() => reporter.captureException(same(e), stackTrace: s));\n',
      ),
      <int>[2],
    );
  });

  test('allows an ordinary assertion', () {
    expect(
      lines(
        '  expect(result, 3);\n  expect(find.text("a"), findsOneWidget);\n',
      ),
      isEmpty,
    );
  });

  test('flags captureException verify in a block body with no expect', () {
    expect(
      lines(
        '  verify(() { reporter.captureException(any()); });\n'
        '  verify(() => reporter.log(any()));\n'
        '  verify(() => reporter.captureException(any()));\n'
        '  verify(reporter.captureException);\n',
      ),
      <int>[2, 4],
    );
  });

  test('reports expect and verify violations together in source order', () {
    expect(
      lines(
        '  expect(x, x);\n'
        '  verify(() => r.captureException(any()));\n'
        '  expect(1, 2);\n',
      ),
      <int>[2, 3, 4],
    );
  });

  test('isLeft is checked elsewhere only within the same body', () {
    expect(
      lines(
        '  test("a", () { expect(r.isLeft(), isTrue); });\n'
        '  test("b", () { expect(s.isLeft(), isTrue); expect(s.value, 1); });\n'
        '  test("c", () { expect(t.isRight(), isFalse); expect(q, t); });\n'
        '  test("d", () { expect(u.isRight(), isTrue); u.fold(f, g); });\n'
        '  test("e", () { expect(w.isLeft(), isTrue); expect(w.isRight(), isFalse); });\n'
        '  test("f", () { expect(r.value, 1); });\n',
      ),
      <int>[2],
    );
  });
}
