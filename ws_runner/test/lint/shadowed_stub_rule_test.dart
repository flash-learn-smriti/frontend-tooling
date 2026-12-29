import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kRule = 'smriti/shadowed-stub';
const String kMessage =
    'this stub returns what the any() stub in setUp already returns, so '
    'wrong arguments still pass; drop it and verify the call with the '
    'literal arguments';

void main() {
  List<int> lines(String body) =>
      violationLines(const ShadowedStubRule(), 'void main() {\n$body}\n');

  test('has the rule id, guide and covers', () {
    const ShadowedStubRule rule = ShadowedStubRule();

    expect(rule.id, kRule);
    expect(rule.guide, 'docs/guides/testing.md#Lint rules');
    expect(rule.covers, contains(kRule));
  });

  test('applies to test sources only', () {
    const ShadowedStubRule rule = ShadowedStubRule();

    expect(rule.appliesTo('packages/foo/test/a_test.dart'), isTrue);
    expect(rule.appliesTo('packages/foo/lib/a.dart'), isFalse);
    expect(
      violationLines(
        rule,
        "void main() {\n  setUp(() { when(() => r.f(any())).thenReturn(x); });\n  test('a', () { when(() => r.f(7)).thenReturn(x); });\n}\n",
        path: 'packages/foo/lib/a.dart',
      ),
      isEmpty,
    );
  });

  test('flags a literal stub that returns the setUp any() value', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      <int>[6],
    );
  });

  test('flags thenAnswer when the callback matches ignoring whitespace', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenAnswer((_) async => Right(route));\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenAnswer((_) async =>   Right( route ));\n'
        '  });\n',
      ),
      <int>[6],
    );
  });

  test('flags a named any() in setUp matched by a literal named argument', () {
    expect(
      lines(
        '  setUp(() {\n'
        "    when(() => repo.find(id: any(named: 'id'))).thenReturn(route);\n"
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(id: 7)).thenReturn(route);\n'
        '  });\n',
      ),
      <int>[6],
    );
  });

  test('flags captureAny() in setUp as an any stub', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(captureAny())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      <int>[6],
    );
  });

  test('flags a shadowed stub inside testWidgets and blocTest bodies', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  testWidgets('a', (tester) async {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n'
        "  blocTest<Bloc, State>('b', build: () {\n"
        '    when(() => repo.find(8)).thenReturn(route);\n'
        '    return bloc;\n'
        '  });\n',
      ),
      <int>[6, 9],
    );
  });

  test('flags a setUp inside a group', () {
    expect(
      lines(
        "  group('g', () {\n"
        '    setUp(() {\n'
        '      when(() => repo.find(any())).thenReturn(route);\n'
        '    });\n'
        "    test('a', () {\n"
        '      when(() => repo.find(7)).thenReturn(route);\n'
        '    });\n'
        '  });\n',
      ),
      <int>[7],
    );
  });

  test('reports a when split across lines at the when line', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(\n'
        '      () => repo.find(7),\n'
        '    ).thenReturn(route);\n'
        '  });\n',
      ),
      <int>[6],
    );
  });

  test('reports each shadowed stub in source order', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n'
        "  test('b', () {\n"
        '    when(() => repo.find(8)).thenReturn(route);\n'
        '  });\n',
      ),
      <int>[6, 9],
    );
  });

  test('reports the exact message', () {
    expect(
      violationMessages(
        const ShadowedStubRule(),
        'void main() {\n'
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n'
        '}\n',
      ),
      <String>['6 $kMessage'],
    );
  });

  test('does not flag a stub that returns a different value', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(other);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a different method', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.load(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a different target', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => other.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a literal stub with no any() stub in setUp', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(6)).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a literal stub written inside setUp itself', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a test stub that uses any() or captureAny()', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        "    when(() => repo.find(any(named: 'id'))).thenReturn(route);\n"
        '    when(() => repo.find(captureAny())).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a file with no setUp', () {
    expect(
      lines(
        "  test('a', () {\n"
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not use a setUp from another file', () {
    final List<LintViolation> found =
        LintEngine(<LintRule>[const ShadowedStubRule()]).run(<String, String>{
          'packages/foo/test/setup_test.dart':
              'void main() {\n'
              '  setUp(() {\n'
              '    when(() => repo.find(any())).thenReturn(route);\n'
              '  });\n'
              '}\n',
          kTestPath:
              'void main() {\n'
              "  test('a', () {\n"
              '    when(() => repo.find(7)).thenReturn(route);\n'
              '  });\n'
              '}\n',
        });

    expect(found, isEmpty);
  });

  test('flags only the literal whose answer setUp also returns', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '    when(() => repo.find(any())).thenReturn(other);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => repo.find(7)).thenReturn(other);\n'
        '    when(() => repo.find(8)).thenReturn(third);\n'
        '  });\n',
      ),
      <int>[7],
    );
  });

  test('does not flag a literal stub whose closure has a block body', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() { return repo.find(7); }).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a literal stub whose call has no target', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        '    when(() => find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a literal stub that throws', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  test('a', () {\n"
        "    when(() => repo.find(7)).thenThrow(StateError('x'));\n"
        '  });\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a literal stub outside a test or setUp body', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        '  void helper() {\n'
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  }\n',
      ),
      isEmpty,
    );
  });

  test('does not flag a literal stub inside a group body', () {
    expect(
      lines(
        '  setUp(() {\n'
        '    when(() => repo.find(any())).thenReturn(route);\n'
        '  });\n'
        "  group('g', () {\n"
        '    when(() => repo.find(7)).thenReturn(route);\n'
        '  });\n',
      ),
      isEmpty,
    );
  });
}
