import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

final RegExp _kHeaderPattern = RegExp(
  r'^[ \t]*(abstract\s+)?(?:(?:base|final|sealed|interface)\s+)*class\s+(\w+)([^{;]*)\{',
  multiLine: true,
);

List<String> _actualShape(Iterable<RegExpMatch> ms) => <String>[
  for (final RegExpMatch m in ms)
    '${m.start}-${m.end}|${m.group(1)}|${m.group(2)}|${m.group(3)}',
];

List<String> _expectedShape(Iterable<RegExpMatch> ms) => <String>[
  for (final RegExpMatch m in ms)
    <Object?>[
      m.start,
      '-',
      m.end,
      '|',
      m.group(1),
      '|',
      m.group(2),
      '|',
      m.group(3),
    ].join(),
];

void main() {
  group('classHeaderMatches', () {
    const List<String> samples = <String>[
      '',
      'class A {}',
      '  \tclass A extends B {}\nclass C {}',
      'abstract\nclass A {}',
      'abstract  base\n\n  final\n class A {}\n',
      'sealed class A {}\r\nfinal class B extends A {}\r\n',
      'class A\rclass B {}\rinterface class C {}',
      'x class A {}\nsubclass B {}\nclass_ C {}',
      'class A extends B<class C {}> {}\nclass D {}',
      'class A; class B {}\nclass C {}',
      'class A\nextends B\n{}\nclass E extends A { class F {} }\nclass G {}',
      'mixin class A {}\nbase mixin class B {}\nenum E { a }\nclass H {}',
      '\u2028class A {}\u2029class B {}',
      'class A extends B { // class C {}\n}\n  class D {}',
      'abstract interface class A {}\nabstract final class B {}',
      'class A {} class B {}',
      'class',
      'abstract',
      '  ',
    ];

    test('finds exactly what the multiline pattern finds', () {
      for (final String s in samples) {
        expect(
          _actualShape(classHeaderMatches(s)),
          _expectedShape(_kHeaderPattern.allMatches(s)),
          reason: s,
        );
      }
    });

    test('reports names, abstract flags and header text at line starts', () {
      final List<RegExpMatch> ms = classHeaderMatches(
        'abstract base class Foo extends Bar {}\n  final class Baz {}\n',
      );
      expect(ms.map((RegExpMatch m) => m.group(2)), <String>['Foo', 'Baz']);
      expect(ms.map((RegExpMatch m) => m.group(1) != null), <bool>[
        true,
        false,
      ]);
      expect(ms.first.group(3), ' extends Bar ');
    });

    test('a header must start its line: inline or after a semicolon', () {
      expect(classHeaderMatches('x class A {}\n'), isEmpty);
      expect(classHeaderMatches('class A; class B {}\n'), isEmpty);
    });

    test('agrees on every prefix and suffix of a tricky source', () {
      final String s = samples.join('\n');
      for (int i = 0; i < s.length; i += 3) {
        for (final String t in <String>[s.substring(i), s.substring(0, i)]) {
          expect(
            _actualShape(classHeaderMatches(t)),
            _expectedShape(_kHeaderPattern.allMatches(t)),
          );
        }
      }
    });
  });

  const String path = 'packages/a/lib/a.dart';
  List<String> run(String src) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      AnalyticsNameRule(),
    ]).run(<String, String>{path: src}))
      '${v.path}:${v.line} ${v.message.split(' ').first}',
  ];

  test('applies to apps/*/lib and packages/*/lib only (A22)', () {
    final AnalyticsNameRule r = AnalyticsNameRule();
    expect(r.id, 'smriti/analytics-name');
    expect(r.appliesTo('packages/a/lib/x.dart'), isTrue);
    expect(r.appliesTo('apps/smriti/lib/x.dart'), isTrue);
    expect(r.appliesTo('packages/a/test/x_test.dart'), isFalse);
    expect(r.appliesTo('tool/ws_runner/lib/x.dart'), isFalse);
  });

  test('follows an extends chain into another file, also when only the child file is checked (A22)', () {
    final Map<String, String> parent = <String, String>{
      'packages/b/lib/v.dart':
          'abstract class V extends Cubit<int> implements AnalyticsNamed {}\n',
    };
    const Map<String, String> child = <String, String>{
      'packages/a/lib/c.dart': 'class C extends V {}\n',
    };
    final List<LintViolation> v = LintEngine(<LintRule>[AnalyticsNameRule()])
        .run(child, workspace: () => parent);
    expect(v.map((LintViolation x) => '${x.path}:${x.line}'), <String>[
      'packages/a/lib/c.dart:1',
    ]);
    expect(v.single.message, contains("analyticsName => 'C'"));
    expect(v.single.guide, 'docs/guides/state_management.md#Conventions');
  });

  test('reports a concrete Cubit with no analyticsName as path:line and class name (A22)', () {
    expect(run('\nclass X extends Cubit<int> {}\n'), <String>[
      'packages/a/lib/a.dart:2 X',
    ]);
  });

  test('reports a bloc whose analyticsName returns another name (A22)', () {
    expect(
      run('''
class X extends Bloc<int, int> implements AnalyticsNamed {
  String get analyticsName => 'Y';
}
'''),
      <String>['packages/a/lib/a.dart:1 X'],
    );
  });

  test('reports an unnamed subclass of a workspace bloc, including one split across lines (A22)', () {
    expect(
      run('''
abstract class B extends Cubit<int> implements AnalyticsNamed {}
class C extends B {}
class D
    extends Bloc<int, int>
    with HighFrequencyBloc {}
'''),
      <String>['packages/a/lib/a.dart:2 C', 'packages/a/lib/a.dart:3 D'],
    );
  });

  test('reports a class missing implements AnalyticsNamed even with the getter (A22)', () {
    expect(
      run('''
class X extends Cubit<int> {
  String get analyticsName => 'X';
}
'''),
      <String>['packages/a/lib/a.dart:1 X'],
    );
  });

  test('does not report an abstract class (A22)', () {
    expect(run('abstract class X extends Cubit<int> {}'), isEmpty);
  });

  test('passes a bloc with implements AnalyticsNamed and analyticsName returning its own class name (A22)', () {
    expect(
      run('''
abstract class V extends Cubit<int> implements AnalyticsNamed {}
class X extends Cubit<int> implements AnalyticsNamed {
  @override
  String get analyticsName => 'X';
}
class Y extends V {
  @override
  String get analyticsName { return "Y"; }
}
'''),
      isEmpty,
    );
  });

  group('name checks', () {
    test('implements AnalyticsNamed without any analyticsName is reported', () {
      expect(
        run('class X extends Cubit<int> implements AnalyticsNamed {}\n'),
        <String>['packages/a/lib/a.dart:1 X'],
      );
    });

    test('a mention of analyticsName that is not a getter is reported', () {
      expect(
        run(
          'class X extends Cubit<int> implements AnalyticsNamed {\n'
          "  String analyticsName = 'X';\n}\n",
        ),
        <String>['packages/a/lib/a.dart:1 X'],
      );
    });

    test(
      'a double-quoted arrow getter and a braced multi-line getter pass',
      () {
        expect(
          run(
            'class X extends Cubit<int> implements AnalyticsNamed {\n'
            '  String get analyticsName => "X";\n}\n'
            'class Y extends Cubit<int> implements AnalyticsNamed {\n'
            "  String get analyticsName {\n    return 'Y';\n  }\n}\n",
          ),
          isEmpty,
        );
      },
    );
  });

  group('pins', () {
    test('a file without extends reports nothing', () {
      expect(run('class X {}\nclass Y implements Cubit<int> {}\n'), isEmpty);
    });

    test('a class header split by unusual whitespace keeps its line', () {
      expect(run('\n\nclass\t\n  X\n\textends   Cubit<int> {}\n'), <String>[
        'packages/a/lib/a.dart:3 X',
      ]);
    });

    test('a two-hop parent chain across files reports the child only', () {
      final List<LintViolation> v = LintEngine(<LintRule>[AnalyticsNameRule()])
          .run(
            <String, String>{'packages/a/lib/c.dart': 'class C extends M {}\n'},
            workspace: () => <String, String>{
              'packages/b/lib/m.dart': 'abstract class M extends V {}\n',
              'packages/b/lib/v.dart': 'abstract class V extends Cubit<int> implements AnalyticsNamed {}\n',
            },
          );
      expect(v.map((LintViolation x) => '${x.path}:${x.line}'), <String>[
        'packages/a/lib/c.dart:1',
      ]);
    });

    test('an analyticsName in another class does not name this one', () {
      expect(
        run(
          'class A extends Cubit<int> implements AnalyticsNamed {\n'
          "  String get analyticsName => 'A';\n}\n"
          'class B extends Cubit<int> implements AnalyticsNamed {}\n',
        ),
        <String>['packages/a/lib/a.dart:4 B'],
      );
    });
  });

  group('mayReport gate (needs the new hook)', () {
    final AnalyticsNameRule r = AnalyticsNameRule();
    test('needs both extends and class', () {
      expect(r.mayReport(path, 'class X extends Cubit<int> {}'), isTrue);
      expect(r.mayReport(path, 'class X {}'), isFalse);
      expect(r.mayReport(path, 'mixin M on Cubit<int> {}'), isFalse);
      expect(r.mayReport(path, 'extends'), isFalse);
      expect(r.mayReport(path, ''), isFalse);
    });
  });
}
