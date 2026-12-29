import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/a.dart';
  List<int> run(String src) =>
      violationLines(OnePublicTypeRule(), src, path: path);

  test('flags every public type after the first', () {
    expect(
      run('class A {}\nmixin B {}\nenum CEnum { c }\nclass _D {}\n'),
      <int>[2, 3],
    );
  });

  test('allows the subtypes of a sealed or freezed class', () {
    expect(
      run(
        'sealed class F {}\nclass G extends F {}\nclass H implements F {}\n'
        '@freezed\nabstract class S with _\$S {}\nclass T extends S {}\n',
      ),
      <int>[4],
    );
  });

  test('allows the actions of an intent declared in the same file', () {
    expect(
      run(
        'class GoIntent extends Intent {}\n'
        'class GoAction extends ContextAction<GoIntent> {}\n'
        'class OtherAction extends Action<FarIntent> {}\n',
      ),
      <int>[3],
    );
  });

  test('allows subtypes of a sealed class declared in another file', () {
    final List<LintViolation>
    v = LintEngine(<LintRule>[OnePublicTypeRule()]).run(
      <String, String>{
        'packages/a/lib/src/p.dart':
            "part of 'f.dart';\nclass G extends F {}\nclass H extends F {}\n",
      },
      workspace: () => <String, String>{
        'packages/a/lib/src/f.dart': 'sealed class F {}\n',
      },
    );
    expect(v, isEmpty);
  });

  test('a sealed class of another member does not open a family', () {
    final List<LintViolation> v = LintEngine(<LintRule>[OnePublicTypeRule()])
        .run(
          <String, String>{
            'packages/a/lib/src/p.dart':
                'class G extends F {}\nclass H extends F {}\n',
          },
          workspace: () => <String, String>{
            'packages/b/lib/src/f.dart': 'sealed class F {}\n',
            'packages/a/lib/src/q.dart': '@freezed\nclass K {}\n',
          },
        );
    expect(v.map((LintViolation x) => '${x.path}:${x.line}'), <String>[
      'packages/a/lib/src/p.dart:2',
    ]);
  });

  test('a freezed class of the same member opens a family', () {
    final List<LintViolation> v = LintEngine(<LintRule>[OnePublicTypeRule()])
        .run(
          <String, String>{
            'packages/a/lib/src/p.dart':
                'class G extends K {}\nclass H extends K {}\n',
          },
          workspace: () => <String, String>{
            'packages/a/lib/src/q.dart': '@Freezed()\nclass K {}\n',
          },
        );
    expect(v, isEmpty);
  });

  test('skips a form bloc inputs.dart', () {
    expect(
      OnePublicTypeRule().appliesTo('packages/a/lib/src/b/x_bloc/inputs.dart'),
      isFalse,
    );
  });

  group('pins', () {
    test('one class plus a className identifier reports nothing', () {
      expect(run('class A {}\nfinal int className = 1;\n'), isEmpty);
    });

    test('two public classes report the second', () {
      expect(run('class A {}\nclass B {}\n'), <int>[2]);
    });

    test('a mixin class and an enum report the enum', () {
      expect(run('mixin class M {}\nenum E { e }\n'), <int>[2]);
    });

    test('an extension type and a class report the class', () {
      expect(run('extension type const T(int v) {}\nclass A {}\n'), <int>[2]);
    });

    test('a single class reports nothing', () {
      expect(run('class A {}\n'), isEmpty);
    });
  });

  test('an action without a type argument does not bind a local intent', () {
    expect(
      run(
        'class GoIntent extends Intent {}\nclass GoAction extends Action {}\n',
      ),
      <int>[2],
    );
  });

  test('a non-Action superclass with a local type argument does not bind', () {
    expect(
      run('class GoIntent {}\nclass Box extends Wrapper<GoIntent> {}\n'),
      <int>[2],
    );
  });

  const String beside =
      'is a second public type beside A; move it to its own file or a '
      '`part` file, or make it private';

  test('reports the second public type with the exact message', () {
    expect(
      violationMessages(
        OnePublicTypeRule(),
        'class A {}\nclass B {}\n',
        path: path,
      ),
      <String>['2 B $beside'],
    );
  });

  test('names the first public type after skipping private declarations', () {
    expect(
      violationMessages(
        OnePublicTypeRule(),
        'class _P {}\nclass A {}\nclass B {}\n',
        path: path,
      ),
      <String>['3 B $beside'],
    );
  });

  group('mayReport gate (needs the new hook)', () {
    final OnePublicTypeRule r = OnePublicTypeRule();
    test('true only with at least two type keyword occurrences', () {
      expect(r.mayReport(path, 'class A {}'), isFalse);
      expect(r.mayReport(path, 'int x = 1;'), isFalse);
      expect(r.mayReport(path, ''), isFalse);
      expect(r.mayReport(path, 'class A {}\nclass B {}'), isTrue);
      expect(r.mayReport(path, 'class A {}\nfinal int className = 1;'), isTrue);
      expect(r.mayReport(path, 'mixin M {}\nenum E { e }'), isTrue);
      expect(r.mayReport(path, 'mixin class M {}'), isTrue);
      expect(
        r.mayReport(path, 'extension type T(int v) {}\nclass A {}'),
        isTrue,
      );
    });
  });
}
