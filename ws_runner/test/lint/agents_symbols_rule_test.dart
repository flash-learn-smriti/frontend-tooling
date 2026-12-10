import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kAgents = 'packages/a/AGENTS.md';

String _pubspec(String name, List<String> deps) {
  final StringBuffer b = StringBuffer(
    'name: $name\nversion: 1.0.0\ndependencies:\n',
  );
  for (final String d in deps) {
    b.writeln('  $d: ^1.0.0');
  }
  return '$b';
}

Map<String, String> _ws(
  String doc, {
  String path = _kAgents,
  Map<String, String> extra = const <String, String>{},
}) => <String, String>{
  'packages/a/pubspec.yaml': _pubspec('a', <String>['b']),
  'packages/b/pubspec.yaml': _pubspec('b', <String>[]),
  'packages/c/pubspec.yaml': _pubspec('c', <String>[]),
  'apps/smriti/pubspec.yaml': _pubspec('smriti', <String>['a']),
  'packages/a/lib/a.dart': 'class LocalThing {}\n',
  'packages/a/test/a_test.dart': 'void main() {\n  TestThing();\n}\n',
  'packages/b/lib/b.dart': 'class DepThing {}\n',
  'packages/c/lib/c.dart': 'class OnlyInC {}\n',
  'apps/smriti/lib/app.dart': 'class AppThing {}\n',
  path: doc,
  ...extra,
};

List<LintViolation> _violations(Map<String, String> sources) =>
    LintEngine(<LintRule>[AgentsSymbolsRule()]).run(sources);

List<int> _lines(Map<String, String> sources) => <int>[
  for (final LintViolation v in _violations(sources)) v.line,
];

void main() {
  test('has the id, a guide path and is cross-file', () {
    final AgentsSymbolsRule rule = AgentsSymbolsRule();
    expect(rule.id, 'smriti/agents-symbols');
    expect(rule.guide, 'docs/guides/code_style.md#Custom lint rules');
    expect(rule.crossFile, isTrue);
  });

  group('identifiers', () {
    test('a name that no source declares is a violation on its line', () {
      final List<LintViolation> v = _violations(
        _ws('# A\n\nUse `Gone` here.\n'),
      );
      expect(v, hasLength(1));
      expect(v.single.rule, 'smriti/agents-symbols');
      expect(v.single.path, _kAgents);
      expect(v.single.line, 3);
      expect(v.single.message, contains('Gone'));
    });

    test(
      'names declared or used in own lib, a dependency, own test and apps',
      () {
        expect(
          _lines(_ws('`LocalThing` `DepThing` `TestThing` `AppThing`\n')),
          isEmpty,
        );
      },
    );

    test('a name only in a package outside the dependencies fails', () {
      expect(_lines(_ws('`OnlyInC`\n')), <int>[1]);
    });

    test('README.md is checked the same way', () {
      expect(_lines(_ws('Use `Gone`.\n', path: 'packages/a/README.md')), <int>[
        1,
      ]);
      expect(
        _lines(_ws('Use `LocalThing`.\n', path: 'packages/a/README.md')),
        isEmpty,
      );
    });
  });

  group('paths', () {
    test('an existing file, a directory and a brace group resolve', () {
      expect(
        _lines(
          _ws(
            'Read `lib/src/x.dart`.\n'
            'Dir `lib/src/`.\n'
            'Arb `lib/l10n/a_{en,bn}.arb`.\n'
            'Dep `lib/b.dart`.\n',
            extra: <String, String>{
              'packages/a/lib/src/x.dart': 'class X {}\n',
              'packages/a/lib/l10n/a_en.arb': '{}\n',
              'packages/a/lib/l10n/a_bn.arb': '{}\n',
            },
          ),
        ),
        isEmpty,
      );
    });

    test('a missing file under lib/ fails', () {
      expect(_lines(_ws('Read `lib/src/gone.dart`.\n')), <int>[1]);
    });
  });

  group('skipped tokens', () {
    test('package names, commands, constants, file names and globs', () {
      expect(
        _lines(
          _ws(
            '`feature_deck` `just lint` `BLOCK_USB_DEBUGGING` '
            '`pubspec.yaml` `lib/**/*.dart`\n',
          ),
        ),
        isEmpty,
      );
    });

    test('names inside a fenced code block', () {
      expect(_lines(_ws('```\nGone()\n```\n')), isEmpty);
    });

    test('names inside a generated block', () {
      expect(
        _lines(_ws('<!-- generated:barrel -->\n`Gone`\n<!-- /generated -->\n')),
        isEmpty,
      );
    });
  });

  group('call and member names', () {
    final Map<String, String> foo = <String, String>{
      'packages/a/lib/foo.dart': 'class Foo {\n  void bar() {}\n}\n',
    };

    test('Foo.bar() passes when both segments are known', () {
      expect(_lines(_ws('`Foo.bar()`\n', extra: foo)), isEmpty);
    });

    test('an unknown member segment fails', () {
      expect(_lines(_ws('`Foo.nope()`\n', extra: foo)), <int>[1]);
    });

    test('an unknown type segment fails', () {
      expect(_lines(_ws('`Nope.bar()`\n', extra: foo)), <int>[1]);
    });
  });

  group('comments and blocks', () {
    test('a name that appears only in a // comment line fails', () {
      expect(
        _lines(
          _ws(
            'Use `CommentOnly`.\n',
            extra: <String, String>{
              'packages/a/lib/comment.dart': '// class CommentOnly {}\n',
            },
          ),
        ),
        <int>[1],
      );
    });

    test('TODO describe inside a map block is a violation', () {
      expect(
        _lines(
          _ws(
            '<!-- generated:map -->\n'
            '- `src/`\n'
            '  - `x.dart` — TODO describe\n'
            '<!-- /generated -->\n',
          ),
        ),
        <int>[3],
      );
    });

    test('deleting the declaring file turns a passing doc into a failure', () {
      final Map<String, String> sources = _ws(
        'Uses `KeepThing`.\n',
        extra: <String, String>{
          'packages/a/lib/keep.dart': 'class KeepThing {}\n',
        },
      );
      expect(_lines(sources), isEmpty);
      sources.remove('packages/a/lib/keep.dart');
      expect(_lines(sources), <int>[1]);
    });
  });

  group('sources', () {
    test('reportsOn is true only for a package AGENTS.md or README.md', () {
      final AgentsSymbolsRule r = AgentsSymbolsRule();
      expect(r.reportsOn('packages/a/AGENTS.md'), isTrue);
      expect(r.reportsOn('packages/a/README.md'), isTrue);
      expect(r.reportsOn('packages/a/lib/a.dart'), isFalse);
      expect(r.reportsOn('apps/smriti/AGENTS.md'), isFalse);
    });

    test(
      'appliesTo covers the docs and hand-written dart, arb and pubspec',
      () {
        final AgentsSymbolsRule r = AgentsSymbolsRule();
        expect(r.appliesTo('packages/a/AGENTS.md'), isTrue);
        expect(r.appliesTo('packages/a/lib/a.dart'), isTrue);
        expect(r.appliesTo('packages/a/lib/l10n/a_en.arb'), isTrue);
        expect(r.appliesTo('packages/a/pubspec.yaml'), isTrue);
      },
    );

    test('README.md is a lint source', () {
      expect(isLintSource('packages/a/README.md'), isTrue);
    });
  });
}
