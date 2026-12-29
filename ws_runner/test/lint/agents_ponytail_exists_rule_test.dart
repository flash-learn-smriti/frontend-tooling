import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kAgents = 'packages/a/AGENTS.md';

Map<String, String> _ws(
  String doc, {
  String path = _kAgents,
  Map<String, String> extra = const <String, String>{},
}) => <String, String>{
  'packages/a/pubspec.yaml': 'name: a\nversion: 1.0.0\n',
  'packages/b/pubspec.yaml': 'name: b\nversion: 1.0.0\n',
  'apps/smriti/pubspec.yaml': 'name: smriti\nversion: 1.0.0\n',
  'packages/a/lib/src/x.dart': '// ponytail: a limit\nclass X {}\n',
  'packages/a/lib/src/y.dart': 'class Y {}\n',
  'packages/a/lib/src/foo.dart':
      'class Foo {\n  // ponytail: a gap\n  void bar() {}\n}\n',
  'packages/a/lib/src/plain.dart': 'class Plain {\n  void bar() {}\n}\n',
  'packages/a/lib/src/user.dart':
      '// ponytail: a note\nvoid f() => <Object>[Foo(), Plain()];\n',
  'packages/b/lib/src/z.dart': '// ponytail: other package\nclass Z {}\n',
  'apps/smriti/lib/app.dart': 'class AppThing {}\n',
  path: doc,
  ...extra,
};

List<LintViolation> _violations(Map<String, String> sources) =>
    LintEngine(<LintRule>[AgentsPonytailExistsRule()]).run(sources);

List<int> _lines(Map<String, String> sources) => <int>[
  for (final LintViolation v in _violations(sources)) v.line,
];

void main() {
  test('has the id, a guide path and is cross-file', () {
    final AgentsPonytailExistsRule rule = AgentsPonytailExistsRule();
    expect(rule.id, 'smriti/agents-ponytail-exists');
    expect(rule.guide, 'docs/guides/code_style.md#Comments');
    expect(rule.crossFile, isTrue);
  });

  group('path form', () {
    test('a cited file that still carries a ponytail passes', () {
      expect(_lines(_ws('1. `ponytail:` in `src/x.dart` — why.\n')), isEmpty);
    });

    test('a citation that starts with lib/ resolves the same way', () {
      expect(
        _lines(_ws('1. `ponytail:` in `lib/src/x.dart` — why.\n')),
        isEmpty,
      );
    });

    test(
      'a cited file that lost its ponytail fails with the exact message',
      () {
        final List<LintViolation> v = _violations(
          _ws('Intro.\n\n1. `ponytail:` in `src/y.dart` — gap.\n'),
        );
        expect(v, hasLength(1));
        expect(v.single.rule, 'smriti/agents-ponytail-exists');
        expect(v.single.path, _kAgents);
        expect(v.single.line, 3);
        expect(
          v.single.message,
          'AGENTS.md cites a ponytail: in src/y.dart that the code no longer '
          'carries; add the ponytail: or drop the claim',
        );
      },
    );

    test('a cited file that does not exist fails on its line', () {
      expect(
        _lines(_ws('Intro.\n\n1. `ponytail:` in `src/gone.dart` — x.\n')),
        <int>[3],
      );
    });

    test('one resolved file carrying a ponytail satisfies the citation', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `x.dart` — why.\n',
            extra: <String, String>{
              'packages/a/lib/other/x.dart': 'class Q {}\n',
            },
          ),
        ),
        isEmpty,
      );
    });

    test('a workspace path into another package resolves there', () {
      expect(
        _lines(_ws('1. `ponytail:` in `packages/b/lib/src/z.dart` — x.\n')),
        isEmpty,
      );
      expect(
        _lines(_ws('1. `ponytail:` in `packages/b/lib/src/gone.dart` — x.\n')),
        <int>[1],
      );
    });

    test('a citation resolves only within its own package', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `src/z.dart` — why.\n',
            extra: <String, String>{
              'packages/b/lib/src/z.dart': '// ponytail: b\nclass Zb {}\n',
            },
          ),
        ),
        <int>[1],
      );
    });

    test('a citation phrased without a file name is ignored', () {
      expect(
        _lines(_ws('5. `ponytail:` in the three `inputs.dart` files.\n')),
        isEmpty,
      );
    });
  });

  group('symbol form', () {
    test('a declaring file that carries a ponytail passes', () {
      expect(_lines(_ws('1. `ponytail:` on `X` — why.\n')), isEmpty);
    });

    test('a declaring file without a ponytail fails, even if another file '
        'with one mentions the symbol', () {
      expect(_lines(_ws('1. `ponytail:` on `Plain` — why.\n')), <int>[1]);
    });

    test('Class.member passes when the declaring file mentions the member '
        'and carries a ponytail', () {
      expect(_lines(_ws('1. `ponytail:` on `Foo.bar` — why.\n')), isEmpty);
    });

    test('Class.member fails when the declaring file does not mention the '
        'member', () {
      expect(_lines(_ws('1. `ponytail:` on `Foo.nope` — why.\n')), <int>[1]);
    });

    test('Class.member fails when the declaring file has no ponytail', () {
      expect(_lines(_ws('1. `ponytail:` on `Plain.bar` — why.\n')), <int>[1]);
    });

    test('a symbol that no lib file declares fails', () {
      expect(_lines(_ws('1. `ponytail:` on `Gone` — why.\n')), <int>[1]);
    });

    test('a symbol declared only in another package fails', () {
      expect(_lines(_ws('1. `ponytail:` on `Z` — why.\n')), <int>[1]);
    });
  });

  group('branch pins', () {
    test('citations inside a ~~~ or ``` fence are ignored', () {
      expect(
        _lines(
          _ws(
            '~~~\n`ponytail:` in `src/gone.dart`\n~~~\n'
            '```\n`ponytail:` on `Gone`\n```\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a citation of a non-Dart file is ignored', () {
      expect(_lines(_ws('1. `ponytail:` in `src/gone.md` — x.\n')), isEmpty);
    });

    test('two citations on one line are both checked, in order', () {
      final List<LintViolation> v = _violations(
        _ws('`ponytail:` in `src/y.dart` and `ponytail:` on `Gone`\n'),
      );
      expect(v.map((LintViolation x) => x.line), <int>[1, 1]);
      expect(v[0].message, contains('src/y.dart'));
      expect(v[1].message, contains('Gone'));
    });

    test('a workspace path to a lib file without a ponytail fails', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `packages/b/lib/src/w.dart` — x.\n',
            extra: <String, String>{
              'packages/b/lib/src/w.dart': 'class W {}\n',
            },
          ),
        ),
        <int>[1],
      );
    });

    test('a symbol that is not an identifier is ignored', () {
      expect(_lines(_ws('1. `ponytail:` on `Foo()` — x.\n')), isEmpty);
    });

    test('enum, function and private declarations pass with a ponytail', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` on `Shade` — x.\n'
            '2. `ponytail:` on `helper` — x.\n'
            '3. `ponytail:` on `_Hidden` — x.\n',
            extra: <String, String>{
              'packages/a/lib/kinds.dart':
                  '// ponytail: k\nenum Shade { light }\n'
                  'int helper() => 1;\n'
                  'class _Hidden {}\n',
            },
          ),
        ),
        isEmpty,
      );
    });

    test('a member name matches only as a whole word', () {
      final Map<String, String> qux = <String, String>{
        'packages/a/lib/qux.dart':
            '// ponytail: q\nclass Qux {\n  void barrier() {}\n}\n',
      };
      expect(
        _lines(_ws('1. `ponytail:` on `Qux.bar` — x.\n', extra: qux)),
        <int>[1],
      );
      expect(
        _lines(_ws('1. `ponytail:` on `Qux.barrier` — x.\n', extra: qux)),
        isEmpty,
      );
    });
  });

  group('where it is checked', () {
    test('apps/smriti/AGENTS.md is checked against its own lib', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` on `AppThing` — why.\n',
            path: 'apps/smriti/AGENTS.md',
            extra: <String, String>{
              'apps/smriti/lib/app.dart': '// ponytail: x\nclass AppThing {}\n',
            },
          ),
        ),
        isEmpty,
      );
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `app.dart` — why.\n',
            path: 'apps/smriti/AGENTS.md',
          ),
        ),
        <int>[1],
      );
    });

    test('a package README.md is checked', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `src/y.dart` — gap.\n',
            path: 'packages/a/README.md',
          ),
        ),
        <int>[1],
      );
    });

    test('other markdown files are not checked', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `src/gone.dart` — gap.\n',
            path: 'packages/a/CHANGELOG.md',
          ),
        ),
        isEmpty,
      );
    });

    test('citations inside a generated block are ignored', () {
      expect(
        _lines(
          _ws(
            '<!-- generated:map -->\n'
            '`ponytail:` in `src/y.dart`\n'
            '<!-- /generated -->\n',
          ),
        ),
        isEmpty,
      );
    });

    test(
      'failing citations outside generated blocks report their own lines',
      () {
        expect(
          _lines(
            _ws(
              '<!-- generated:map -->\n'
              '`ponytail:` in `src/y.dart`\n'
              '<!-- /generated -->\n'
              '`ponytail:` in `src/gone.dart`\n',
            ),
          ),
          <int>[4],
        );
      },
    );

    test('several failing citations report one violation each', () {
      expect(
        _lines(
          _ws(
            '1. `ponytail:` in `src/x.dart` — ok.\n'
            '2. `ponytail:` in `src/y.dart` — gap.\n'
            '3. `ponytail:` on `Plain` — gap.\n',
          ),
        ),
        <int>[2, 3],
      );
    });
  });
}
