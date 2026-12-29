import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

final class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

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

  group('check branches', () {
    test('names inside a ~~~ fenced block are skipped', () {
      expect(_lines(_ws('~~~\n`Gone`\n~~~\n')), isEmpty);
    });

    test('a generated block ends and later lines are checked again', () {
      expect(
        _lines(
          _ws('<!-- generated:x -->\n`Gone`\n<!-- /generated -->\n`Gone2`\n'),
        ),
        <int>[4],
      );
    });

    test('TODO describe and undeclared names report in source order', () {
      expect(
        _lines(
          _ws(
            '`Gone`\n'
            '<!-- generated:map -->\n'
            '- x.dart — TODO describe\n'
            '<!-- /generated -->\n'
            '`Nope`\n',
          ),
        ),
        <int>[1, 3, 5],
      );
    });

    test('a lib path with whitespace or a glob is skipped, a directory and '
        'an app file resolve', () {
      expect(
        _lines(
          _ws(
            '`lib/src/x y.dart` `lib/src/*.dart` `lib/app.dart` `lib/nodir/`\n',
          ),
        ),
        <int>[1],
      );
    });

    test('every brace alternative of a lib path must exist', () {
      expect(
        _lines(
          _ws(
            '`lib/l10n/a_{en,fr}.arb`\n',
            extra: <String, String>{'packages/a/lib/l10n/a_en.arb': '{}\n'},
          ),
        ),
        <int>[1],
      );
    });

    test('a call name is checked even when lowercase, a plain word is not', () {
      expect(_lines(_ws('`plainword` `gone()`\n')), <int>[1]);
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

  group('word matching pins', () {
    List<int> lines(String doc, String lib) =>
        _lines(_ws(doc, extra: <String, String>{'packages/a/lib/w.dart': lib}));

    test(
      'a word on a whole-line comment is not visible, a trailing one is',
      () {
        expect(
          lines(
            '`OnlyComment` `Trailing` `OnlyIndented` `OnlyTab`\n',
            '// OnlyComment\nint x; // Trailing\n   // OnlyIndented\n\t// OnlyTab\n',
          ),
          <int>[1, 1, 1],
        );
      },
    );

    test('unicode leading space before // still marks a comment', () {
      expect(
        lines('`UniSpace` `NoBreak`\n', ' // UniSpace\n　// NoBreak\n'),
        <int>[1, 1],
      );
    });

    test('a digit run before a word does not hide it, an inner one joins', () {
      expect(
        lines(
          '`Abc` `Joined1` `Joined`\n',
          'var x = 3Abc; var y = Joined1x;\n',
        ),
        <int>[1, 1],
      );
    });

    test('words split at dollar, dot and other punctuation', () {
      expect(
        lines('`Left` `Right` `Mid`\n', "var s = 'Left\\\$Right'; Mid.go();\n"),
        <int>[],
      );
    });

    test('a word is whole: a longer or shorter run does not count', () {
      expect(
        lines('`Whole` `Wholesale` `WholeX`\n', 'class Wholesale {}\n'),
        <int>[1, 1],
      );
    });

    test('words in arb and pubspec count, CRLF lines are split', () {
      expect(
        _lines(
          _ws(
            '`ArbKey` `a_pubKey` `CrLfWord`\n',
            extra: <String, String>{
              'packages/a/lib/l10n/a_en.arb': '{"ArbKey": "x"}\n',
              'packages/b/pubspec.yaml': 'name: b\na_pubKey: 1\n',
              'packages/a/lib/crlf.dart': 'int a;\r\nclass CrLfWord {}\r\n',
            },
          ),
        ),
        isEmpty,
      );
    });

    test('segments of a dotted name must each be present', () {
      expect(
        lines(
          '`LocalThing.go` `LocalThing.nope` `go2.LocalThing`\n',
          'void go() {}\nvoid go2() {}\n',
        ),
        <int>[1],
      );
    });

    test('an underscore-led name counts and a doc is not a word source', () {
      expect(
        _lines(
          _ws(
            '`_priv` `OnlyInDoc`\n',
            extra: <String, String>{
              'packages/a/lib/p.dart': 'int _priv;\n',
              'packages/a/NOTES.md': 'OnlyInDoc\n',
            },
          ),
        ),
        <int>[1],
      );
    });

    test('two docs of one package are each checked in turn', () {
      final Map<String, String> both = _ws(
        '`Gone` `LocalThing`\n',
        extra: <String, String>{
          'packages/a/README.md': '`LocalThing` `Other`\n',
        },
      );
      expect(
        <String>[
          for (final LintViolation v in _violations(both))
            '${v.path}:${v.line}',
        ],
        <String>['packages/a/AGENTS.md:1', 'packages/a/README.md:1'],
      );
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

  group('paths on disk', () {
    test('probes the filesystem through the injected HostFiles', () async {
      final Directory root = Directory.systemTemp.createTempSync('agents_');
      addTearDown(() => root.deleteSync(recursive: true));
      final _RecordingFiles files = _RecordingFiles();
      final Map<String, String> targets = _ws(
        '# A\n\nSee `lib/missing.dart`.\n',
      );
      final LintEngine engine = LintEngine(<LintRule>[
        AgentsSymbolsRule(files: files),
      ]);
      await engine.resolve(root.path, targets);
      expect(engine.run(targets).map((LintViolation v) => v.line), <int>[3]);
      expect(
        files.paths,
        contains(p.join(root.path, 'packages/a/lib/missing.dart')),
      );
    });
  });
}
