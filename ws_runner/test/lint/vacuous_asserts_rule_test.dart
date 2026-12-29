import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kUpperBoundMessage =
    'an upper bound of at most one passes when nothing happened; pin '
    'the count with equals, hasLength or isEmpty';

void main() {
  List<int> lines(String body) =>
      violationLines(const VacuousAssertsRule(), 'void main() {\n$body}\n');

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

  test('flags lessThanOrEqualTo(0 or 1) on a length or count', () {
    expect(
      lines(
        '  expect(calls.length, lessThanOrEqualTo(1));\n'
        '  expect(s.callCount, lessThanOrEqualTo(0));\n'
        '  expect(emitted.length, lessThanOrEqualTo(1));\n'
        '  expect(retryCount, lessThanOrEqualTo(1));\n',
      ),
      <int>[2, 3, 4, 5],
    );
  });

  test('flags lessThan(1 or 2) on a length or count', () {
    expect(
      lines(
        '  expect(calls.length, lessThan(2));\n'
        '  expect(s.callCount, lessThan(1));\n'
        '  expect(emitted.length, lessThan(2));\n'
        '  expect(state.retryCount, lessThan(2));\n',
      ),
      <int>[2, 3, 4, 5],
    );
  });

  test('flags verify called with an upper bound of at most one', () {
    expect(
      lines(
        '  verify(() => bloc.emit(any())).called(lessThanOrEqualTo(1));\n'
        '  verify(() => r.f()).called(lessThan(2));\n'
        '  verify(() => r.f()).called(lessThanOrEqualTo(2));\n',
      ),
      <int>[2, 3],
    );
  });

  test('does not flag an upper bound above the threshold on a count', () {
    expect(
      lines(
        '  expect(calls.length, lessThanOrEqualTo(2));\n'
        '  expect(calls.length, lessThan(3));\n'
        '  expect(calls.length, lessThanOrEqualTo(101));\n'
        '  expect(pool.activeCount, lessThanOrEqualTo(pool.capacity));\n'
        '  verify(() => r.f()).called(lessThanOrEqualTo(2));\n'
        '  verify(() => r.f()).called(lessThan(3));\n',
      ),
      isEmpty,
    );
  });

  test('does not flag an upper bound on a value that is not a count', () {
    expect(
      lines(
        '  expect(elapsed.inSeconds, lessThan(60));\n'
        '  expect(total, lessThanOrEqualTo(1));\n'
        '  expect(pool.size, lessThanOrEqualTo(pool.capacity));\n'
        '  expect(pool.capacity, lessThan(2));\n',
      ),
      isEmpty,
    );
  });

  test('reports the at-most-one message on an upper bound count', () {
    expect(
      violationMessages(
        const VacuousAssertsRule(),
        'void main() {\n  expect(calls.length, lessThanOrEqualTo(1));\n}\n',
      ),
      <String>['2 $kUpperBoundMessage'],
    );
  });

  test(
    'reports upper-bound count violations with other violations in order',
    () {
      expect(
        lines(
          '  expect(x, x);\n'
          '  expect(calls.length, lessThan(2));\n'
          '  verify(() => r.f()).called(lessThanOrEqualTo(1));\n'
          '  expect(1, 2);\n',
        ),
        <int>[2, 3, 4, 5],
      );
    },
  );

  test('covers names lessThanOrEqualTo(1)', () {
    expect(const VacuousAssertsRule().covers, contains('lessThanOrEqualTo(1)'));
  });

  test('reports the exact message for each vacuous shape, in order', () {
    expect(
      violationMessages(
        const VacuousAssertsRule(),
        'void main() {\n'
        '  expect(x, x);\n'
        '  expect(1, isTrue);\n'
        '  expect(s, isA<Loaded>());\n'
        '  expect(f(a), f(b));\n'
        '  expect(t, DateTime.now());\n'
        '  final DateTime before = DateTime.now();\n'
        '  expect(t.isAfter(before), isTrue);\n'
        '  test("a", () { expect(loadResult.isLeft(), isTrue); });\n'
        '  verify(() => reporter.captureException(any(), stackTrace: any()));\n'
        '  verify(() => bloc.emit(any())).called(lessThanOrEqualTo(1));\n'
        '}\n',
      ),
      <String>[
        '2 compares `x` with itself',
        '3 asserts the literal `1`, not the code under test',
        '4 a bare `isA<Loaded>()` checks only the type; add `.having(…)` for the fields that matter, or compare with the expected value',
        '5 both sides call `f`, so the expected value comes from the code under test; write the expected value out',
        '6 reads the wall clock; inject `Clock.fixed(…)` and assert the exact instant',
        '8 brackets a value with a DateTime.now() local; inject `Clock.fixed(…)` and assert the exact instant',
        '9 `isLeft()` is the only check on `loadResult`; unwrap it and assert the failure type or the value',
        '10 verify(captureException(any(), …)) passes for any error; match the thrown instance: `captureException(same(error), stackTrace: …)`',
        '11 $kUpperBoundMessage',
      ],
    );
  });

  test('reports a literal null, string or double as the actual value', () {
    expect(
      lines(
        '  expect(null, isNull);\n'
        "  expect('ok', isNotEmpty);\n"
        '  expect(1.5, closeTo(1.5, 0.1));\n',
      ),
      <int>[2, 3, 4],
    );
  });

  test('does not flag a bare isA on a closure actual', () {
    expect(lines('  expect(() => f(), isA<E>());\n'), isEmpty);
  });

  test('flags a count read through a call result', () {
    expect(
      lines(
        '  expect(getItems().length, lessThanOrEqualTo(1));\n'
        '  expect(getItems().length, lessThan(2));\n',
      ),
      <int>[2, 3],
    );
  });

  test('flags DateTime.timestamp() in an assertion', () {
    expect(lines('  expect(stamp, equals(DateTime.timestamp()));\n'), <int>[2]);
  });

  test(
    'passes captureException verify with a named error or many statements',
    () {
      expect(
        lines(
          '  verify(() => r.captureException(error));\n'
          '  verify(() { r.captureException(any()); r.log(); });\n',
        ),
        isEmpty,
      );
    },
  );
}
