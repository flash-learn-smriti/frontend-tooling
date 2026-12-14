import 'package:agentctl/src/gates/domain/assertion_reasons.dart';
import 'package:test/test.dart';

String _src(List<String> lines) => lines.join('\n');

void main() {
  group('assertionReasonProblems', () {
    test('an expect citing a known id has no problems', () {
      final List<String> problems = assertionReasonProblems(
        "expect(actual, 1, reason: 'A1');",
        const <String>{'A1'},
      );
      expect(problems, isEmpty, reason: 'A1');
    });

    test('an expect without a reason is one problem naming its line', () {
      final List<String> problems = assertionReasonProblems(
        _src(<String>['void main() {', '  expect(actual, 1);', '}']),
        const <String>{'A1'},
      );
      expect(problems, hasLength(1), reason: 'A2');
      expect(problems.single, contains('line 2'), reason: 'A2');
    });

    test('a reason id missing from knownIds is one problem naming the id', () {
      final List<String> problems = assertionReasonProblems(
        _src(<String>[
          'void main() {',
          "  expect(actual, 1, reason: 'A9');",
          '}',
        ]),
        const <String>{'A1'},
      );
      expect(problems, hasLength(1), reason: 'A3');
      expect(problems.single, contains('A9'), reason: 'A3');
      expect(problems.single, contains('line 2'), reason: 'A3');
    });

    test('a function declaration named like an assertion is not checked', () {
      final List<String> problems = assertionReasonProblems(
        _src(<String>[
          'void verifyNever(void Function() call, {String? reason}) {}',
        ]),
        const <String>{'A1'},
      );
      expect(problems, isEmpty, reason: 'setup');
    });

    test('reason setup is accepted with no known ids', () {
      final List<String> problems = assertionReasonProblems(
        "expect(actual, 1, reason: 'setup');",
        const <String>{},
      );
      expect(problems, isEmpty, reason: 'A4');
    });

    test(
      'a multi-line expect with a reason on a continuation line is parsed',
      () {
        final String source = _src(<String>[
          'expect(',
          '  actual,',
          '  matcher,',
          "  reason: 'D7',",
          ');',
        ]);
        final List<String> problems = assertionReasonProblems(
          source,
          const <String>{'D7'},
        );
        expect(problems, isEmpty, reason: 'D7');
      },
    );

    test(
      'a multi-line expect without a reason is flagged at its first line',
      () {
        final String source = _src(<String>[
          'expect(',
          '  actual,',
          '  matcher,',
          ');',
          "expect(actual, 2, reason: 'D7');",
        ]);
        final List<String> problems = assertionReasonProblems(
          source,
          const <String>{'D7'},
        );
        expect(problems, hasLength(1), reason: 'D7');
        expect(problems.single, contains('line 1'), reason: 'D7');
      },
    );

    test('verify with a reason is accepted', () {
      final List<String> problems = assertionReasonProblems(
        "verify(() => m.call(), reason: 'A1');",
        const <String>{'A1'},
      );
      expect(problems, isEmpty, reason: 'A6');
    });

    test('verify and verifyNever without a reason are flagged', () {
      final List<String> problems = assertionReasonProblems(
        _src(<String>[
          'verify(() => m.call());',
          'verifyNever(() => m.call());',
        ]),
        const <String>{'A1'},
      );
      expect(problems, hasLength(2), reason: 'A7');
    });

    test('expect text inside a string literal or a comment is ignored', () {
      final String source = _src(<String>[
        "final String s = 'expect(x, 1)';",
        '// expect(y, 2);',
        '/* expect(z, 3) */',
        'print("verify(a)");',
      ]);
      final List<String> problems = assertionReasonProblems(
        source,
        const <String>{},
      );
      expect(problems, isEmpty, reason: 'A8');
    });

    test('a reason given as a variable is flagged', () {
      final List<String> problems = assertionReasonProblems(
        'expect(actual, 1, reason: why);',
        const <String>{'A1'},
      );
      expect(problems, hasLength(1), reason: 'A9');
      expect(problems.single, contains('line 1'), reason: 'A9');
    });

    test('identifiers that end in expect or verify are not matched', () {
      final List<String> problems = assertionReasonProblems(
        _src(<String>['myexpect(actual, 1);', 'myverify(x);']),
        const <String>{},
      );
      expect(problems, isEmpty, reason: 'A10');
    });
  });

  group('assertionReasonProblems comment reason on verify', () {
    List<String> problems(List<String> lines, [Set<String>? ids]) =>
        assertionReasonProblems(_src(lines), ids ?? const <String>{'A1'});

    test('verify with a trailing reason comment has no problems', () {
      expect(
        problems(<String>[
          'verify(() => repo.load()).called(1); // reason: A1',
        ]),
        isEmpty,
        reason: 'A1',
      );
    });

    test('verifyNever with a trailing reason comment has no problems', () {
      expect(
        problems(<String>['verifyNever(() => repo.load()); // reason: A1']),
        isEmpty,
        reason: 'A1',
      );
    });

    test('a multi-line verify with a trailing reason comment is accepted', () {
      expect(
        problems(<String>[
          'verify(',
          '  () => repo.load(),',
          ').called(1); // reason: A1',
        ]),
        isEmpty,
        reason: 'A1',
      );
    });

    test('reason setup in the comment is accepted with no known ids', () {
      expect(
        problems(<String>[
          'verify(() => repo.load()).called(1); // reason: setup',
        ], const <String>{}),
        isEmpty,
        reason: 'A1',
      );
    });

    test('a comment reason id missing from knownIds is one problem', () {
      final List<String> found = problems(<String>[
        'void main() {',
        '  verify(() => repo.load()).called(1); // reason: A9',
        '}',
      ]);
      expect(found, hasLength(1), reason: 'A1');
      expect(found.single, contains('A9'), reason: 'A1');
      expect(found.single, contains('line 2'), reason: 'A1');
    });

    test('a verify with an unrelated trailing comment is still flagged', () {
      final List<String> found = problems(<String>[
        'verify(() => repo.load()).called(1); // pins the load',
      ]);
      expect(found, hasLength(1), reason: 'A1');
      expect(found.single, contains('line 1'), reason: 'A1');
    });

    test('a reason comment on a different line does not satisfy verify', () {
      final List<String> found = problems(<String>[
        '// reason: A1',
        'verify(() => repo.load()).called(1);',
        'final x = 1;',
      ]);
      expect(found, hasLength(1), reason: 'A1');
      expect(found.single, contains('line 2'), reason: 'A1');
    });

    test('a comment reason covers only its own verify statement', () {
      final List<String> found = problems(<String>[
        'verify(() => repo.load()).called(1); // reason: A1',
        'verifyNever(() => repo.save());',
      ]);
      expect(found, hasLength(1), reason: 'A1');
      expect(found.single, contains('line 2'), reason: 'A1');
    });

    test('a comment reason does not satisfy expect', () {
      final List<String> found = problems(<String>[
        'expect(actual, 1); // reason: A1',
      ]);
      expect(found, hasLength(1), reason: 'A1');
      expect(found.single, contains('line 1'), reason: 'A1');
    });

    test('the reason: argument form on verify still works', () {
      expect(
        problems(<String>["verify(() => repo.load(), reason: 'A1');"]),
        isEmpty,
        reason: 'A1',
      );
    });
  });
}
