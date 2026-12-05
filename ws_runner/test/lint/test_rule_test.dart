import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  test(
    'isTestSource is true under test/ and integration_test/ of a member',
    () {
      expect(isTestSource('packages/a/test/x_test.dart'), isTrue);
      expect(isTestSource('apps/smriti/integration_test/flows/f.dart'), isTrue);
      expect(isTestSource('tool/agentctl/test/a/b_test.dart'), isTrue);
      expect(isTestSource('packages/a/lib/src/x.dart'), isFalse);
      expect(isTestSource('packages/a/test/fixture.json'), isFalse);
    },
  );

  test('isIntegrationTestSource is true only under integration_test/', () {
    expect(
      isIntegrationTestSource('apps/smriti/integration_test/f.dart'),
      isTrue,
    );
    expect(isIntegrationTestSource('apps/smriti/test/f_test.dart'), isFalse);
  });

  test(
    'every test-hygiene rule reports testing.md#Lint rules as its guide',
    () {
      for (final LintRule r in defaultLintRules().whereType<TestLintRule>()) {
        expect(r.guide, 'docs/guides/testing.md#Lint rules', reason: r.id);
      }
    },
  );

  CompilationUnit parse(String source) => parseString(content: source).unit;

  List<String> callsAt(CompilationUnit unit, Set<String> names) => <String>[
    for (final MethodInvocation m in topLevelCalls(unit, names))
      '${m.methodName.name}@${unit.lineInfo.getLocation(m.offset).lineNumber}',
  ];

  group('topLevelCalls', () {
    const String source =
        'void main() {\n'
        "  test('a', () {\n"
        '    expect(1, 2);\n'
        '  });\n'
        "  test<int>('b', () {});\n"
        '  x.test();\n'
        '  final f = () => expect(3, 4);\n'
        '}\n'
        'class C {\n'
        "  void m() { test('c', () {}); a.expect(1, 1); }\n"
        '}\n';

    test('returns closure, class-body and generic calls in source order', () {
      expect(callsAt(parse(source), <String>{'test'}), <String>[
        'test@2',
        'test@5',
        'test@10',
      ]);
    });

    test('keeps visit order across several names', () {
      expect(callsAt(parse(source), <String>{'test', 'expect'}), <String>[
        'test@2',
        'expect@3',
        'test@5',
        'expect@7',
        'test@10',
      ]);
    });

    test('different name sets on one unit each return their own subset', () {
      final CompilationUnit unit = parse(source);
      expect(callsAt(unit, <String>{'expect'}), <String>[
        'expect@3',
        'expect@7',
      ]);
      expect(callsAt(unit, <String>{'test'}), hasLength(3));
      expect(callsAt(unit, <String>{'expect'}), hasLength(2));
      expect(callsAt(unit, <String>{'nothing'}), isEmpty);
    });

    test('mutating a returned list does not affect a later call', () {
      final CompilationUnit unit = parse(source);
      topLevelCalls(unit, <String>{'test'}).clear();
      expect(topLevelCalls(unit, <String>{'test'}), hasLength(3));
    });

    test('returns a fresh list each call over the same nodes', () {
      final CompilationUnit unit = parse(source);
      final List<MethodInvocation> a = topLevelCalls(unit, <String>{'test'});
      final List<MethodInvocation> b = topLevelCalls(unit, <String>{'test'});
      expect(identical(a, b), isFalse);
      expect(a, orderedEquals(b));
    });
  });

  test('expectCalls pairs the positionals around a named argument', () {
    final CompilationUnit unit = parse(
      'void main() {\n'
      '  expect(a, reason: "r", b);\n'
      '  expect(a);\n'
      '  expectLater(c, d);\n'
      '  expect(e, f, reason: "r");\n'
      '}\n',
    );
    expect(
      <String>[
        for (final (MethodInvocation m, Expression a, Expression b)
            in expectCalls(unit))
          '${m.methodName.name} ${a.toSource()} ${b.toSource()}',
      ],
      <String>['expect a b', 'expectLater c d', 'expect e f'],
    );
  });
}
