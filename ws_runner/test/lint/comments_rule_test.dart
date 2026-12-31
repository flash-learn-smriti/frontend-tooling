import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String barrel = 'packages/foo/lib/foo.dart';
  const String src = 'packages/foo/lib/src/a.dart';

  List<String> run(Map<String, String> sources) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      CommentsRule(),
    ]).run(sources))
      '${v.path}:${v.line} ${v.message.split(';').first}',
  ];

  test('flags prose, TODO and commented-out code with path and line', () {
    expect(
      run(<String, String>{
        src: '// prose\nvoid f() {\n  // TODO: x\n  // g();\n}\n',
      }),
      <String>[
        '$src:1 prose comment',
        '$src:3 prose comment',
        '$src:4 prose comment',
      ],
    );
  });

  test('flags block and trailing comments', () {
    expect(
      run(<String, String>{
        src: 'int f() => 1; // one\n/* block */\nint g() => /* x */ 2;\n',
      }),
      <String>[
        '$src:1 trailing comment',
        '$src:2 `/* */` comment',
        '$src:3 `/* */` comment',
      ],
    );
  });

  test('allows a ponytail block with same-style continuation lines', () {
    expect(
      run(<String, String>{
        src:
            '// ponytail: only the first page\n// is fetched.\nvoid f() {}\n'
            '/// ponytail: no retry\n/// on timeout.\nvoid g() {}\n',
      }),
      isEmpty,
    );
  });

  test('ends a ponytail block at a gap or a style change', () {
    expect(
      run(<String, String>{
        src:
            '// ponytail: x\n\n// after a gap\n'
            '// ponytail: y\n/// doc style\nvoid f() {}\n',
      }),
      <String>[
        '$src:3 prose comment',
        '$src:5 `///` on a declaration no public library exports',
      ],
    );
  });

  test('allows directives anywhere, trailing included', () {
    expect(
      run(<String, String>{
        src:
            '// ignore_for_file: x\n// dart format off\n// dart format on\n'
            '// coverage:ignore-start\nint f() => 1; // ignore: y\n'
            '// coverage:ignore-end\n// motion-check: drawn still\n',
      }),
      isEmpty,
    );
  });

  test('allows quality-ignore directives, trailing included', () {
    expect(
      run(<String, String>{
        src:
            '// quality-ignore: parameter-count — the callers share one shape\n'
            'int f() => 1; // quality-ignore: cohesion — kept in one place\n',
      }),
      isEmpty,
    );
  });

  test('allows removed-test directives in test files', () {
    expect(
      run(<String, String>{
        'packages/foo/test/a_test.dart':
            '// removed-test: old behavior — behavior is obsolete\n'
            'void main() {}\n',
      }),
      isEmpty,
    );
  });

  test('a word that only starts with quality-ignore is prose', () {
    expect(
      run(<String, String>{
        src: '// quality-ignored by someone\nint f() => 1;\n',
      }),
      <String>['$src:1 prose comment'],
    );
  });

  test('ignores comment markers inside strings', () {
    expect(
      run(<String, String>{
        src: "const String s = '// not a comment /* */';\n",
      }),
      isEmpty,
    );
  });

  test('allows /// on public declarations a barrel exports, and members', () {
    expect(
      run(<String, String>{
        barrel: "/// The foo library.\nlibrary;\nexport 'src/a.dart';\n",
        src:
            '/// A.\nclass A {\n  /// x.\n  final int x = 1;\n'
            '  /// m.\n  void m() {}\n  /// p.\n  void _p() {}\n}\n'
            '/// B.\nclass _B {\n  /// y.\n  int y = 0;\n}\n',
      }),
      <String>[
        '$src:7 `///` on a declaration no public library exports',
        '$src:10 `///` on a declaration no public library exports',
        '$src:12 `///` on a declaration no public library exports',
      ],
    );
  });

  test('follows show and hide, chained exports and package: URIs', () {
    expect(
      run(<String, String>{
        barrel:
            "export 'package:foo/src/a.dart' show A;\n"
            "export 'src/b.dart' hide Hidden;\n",
        src: '/// A.\nclass A {}\n/// Z.\nclass Z {}\n',
        'packages/foo/lib/src/b.dart': "export 'c.dart';\n",
        'packages/foo/lib/src/c.dart':
            '/// C.\nclass C {}\n/// Hidden.\nclass Hidden {}\n',
      }),
      <String>[
        '$src:3 `///` on a declaration no public library exports',
        'packages/foo/lib/src/c.dart:3 `///` on a declaration no public library exports',
      ],
    );
  });

  test('resolves ./, ../ and doubled-slash export uris like a path join', () {
    expect(
      run(<String, String>{
        barrel:
            "export './src/a.dart';\n"
            "export 'src/sub/../b.dart';\n"
            "export 'src//c.dart';\n"
            "export '../bar/lib/d.dart';\n",
        src: '/// A.\nclass A {}\n',
        'packages/foo/lib/src/b.dart': '/// B.\nclass B {}\n',
        'packages/foo/lib/src/c.dart': '/// C.\nclass C {}\n',
        'packages/bar/lib/d.dart': '/// D.\nclass D {}\n',
      }),
      isEmpty,
    );
  });

  test('resolves a part file through its library and treats di/ as public', () {
    expect(
      run(<String, String>{
        'packages/foo/lib/di/foo_di.dart': "part 'part.dart';\n",
        'packages/foo/lib/di/part.dart':
            "part of 'foo_di.dart';\n/// Scope.\nconst String scope = 's';\n",
      }),
      isEmpty,
    );
  });

  test('flags /// in tests, local declarations and unexported files', () {
    expect(
      run(<String, String>{
        barrel: "export 'src/a.dart';\n",
        src: 'void f() {\n  /// local.\n  void g() {}\n}\n',
        'packages/foo/lib/src/other.dart': '/// O.\nclass O {}\n',
        'packages/foo/test/a_test.dart': '/// T.\nvoid main() {}\n',
      }),
      <String>[
        '$src:2 `///` on a declaration no public library exports',
        'packages/foo/lib/src/other.dart:1 `///` on a declaration no public library exports',
        'packages/foo/test/a_test.dart:1 `///` on a declaration no public library exports',
      ],
    );
  });

  test('applies to apps, packages and tool Dart', () {
    final CommentsRule r = CommentsRule();
    expect(r.id, 'smriti/comments');
    expect(r.appliesTo('apps/smriti/lib/main.dart'), isTrue);
    expect(r.appliesTo('packages/foo/test/a_test.dart'), isTrue);
    expect(r.appliesTo('tool/agentctl/bin/agentctl.dart'), isTrue);
    expect(r.appliesTo('packages/foo/analysis_options.yaml'), isFalse);
  });

  group('pins', () {
    test('a URL string without comments reports nothing', () {
      expect(
        run(<String, String>{src: "const String u = 'https://x';\n"}),
        isEmpty,
      );
    });

    test('a path-like string with a single slash reports nothing', () {
      expect(run(<String, String>{src: "const String u = 'a/b';\n"}), isEmpty);
    });

    test('a file reached by two chains with different combinators', () {
      expect(
        run(<String, String>{
          barrel: "export 'src/a.dart' show A;\nexport 'src/m.dart';\n",
          'packages/foo/lib/src/m.dart': "export 'a.dart' hide A;\n",
          src: '/// A.\nclass A {}\n/// B.\nclass B {}\n/// C.\nclass _C {}\n',
        }),
        <String>['$src:5 `///` on a declaration no public library exports'],
      );
    });

    test(
      'a name exported by one chain is public even when another chain hides it',
      () {
        expect(
          run(<String, String>{
            barrel:
                "export 'src/a.dart' show B;\nexport 'src/m.dart' hide B;\n",
            'packages/foo/lib/src/m.dart': "export 'a.dart' show A;\n",
            src: '/// A.\nclass A {}\n/// B.\nclass B {}\n',
          }),
          isEmpty,
        );
      },
    );

    test('more than sixteen chains to one file still decide docs', () {
      final Map<String, String> files = <String, String>{
        barrel: <String>[
          for (int i = 0; i < 20; i++) "export 'src/h$i.dart';",
          '',
        ].join('\n'),
        for (int i = 0; i < 20; i++)
          'packages/foo/lib/src/h$i.dart':
              "export 'a.dart' ${i.isEven ? 'show A' : 'hide Z'};\n",
        src: '/// A.\nclass A {}\n/// Z.\nclass Z {}\n',
      };
      expect(run(files), <String>[
        '$src:3 `///` on a declaration no public library exports',
      ]);
    });

    test('a doc on a part of an unexported library is flagged', () {
      expect(
        run(<String, String>{
          'packages/foo/lib/src/lib.dart': "part 'p.dart';\n",
          'packages/foo/lib/src/p.dart':
              "part of 'lib.dart';\n/// X.\nclass X {}\n",
        }),
        <String>[
          'packages/foo/lib/src/p.dart:2 `///` on a declaration no public library exports',
        ],
      );
    });
  });

  test('allows every exported declaration kind and its members', () {
    expect(
      run(<String, String>{
        barrel: "export 'src/a.dart';\n",
        src:
            '/// M.\nmixin M {}\n'
            '/// E.\nenum E {\n  /// one.\n  one,\n}\n'
            '/// X.\nextension type X(int v) {}\n'
            '/// T.\ntypedef T = int;\n'
            '/// V.\nconst int v = 1;\n'
            '/// Ext.\nextension Ext on int {}\n'
            '/// C.\nclass C {\n  /// named.\n  C.named();\n}\n',
      }),
      isEmpty,
    );
  });

  test('flags /// on a private named constructor of an exported class', () {
    expect(
      run(<String, String>{
        barrel: "export 'src/a.dart';\n",
        src: '/// C.\nclass C {\n  /// hidden.\n  C._();\n}\n',
      }),
      <String>['$src:3 `///` on a declaration no public library exports'],
    );
  });

  test('ignores exports of missing files, dart: and foreign packages', () {
    expect(
      run(<String, String>{
        barrel:
            "export 'dart:async';\nexport 'src/missing.dart';\n"
            "export 'package:bar/src/a.dart';\nexport 'package:foo';\n",
        src: '/// A.\nclass A {}\n',
      }),
      <String>['$src:1 `///` on a declaration no public library exports'],
    );
  });

  group('export uri resolution', () {
    const String unexported =
        '`///` on a declaration no public library exports';

    test('a dart: uri never resolves to a file', () {
      expect(
        run(<String, String>{
          barrel: "export 'dart:async';\n",
          src: '/// A.\nclass A {}\n',
        }),
        <String>['$src:1 $unexported'],
      );
    });

    test('a package: uri of the own package resolves into its lib', () {
      expect(
        run(<String, String>{
          barrel: "export 'package:foo/src/a.dart';\n",
          src: '/// A.\nclass A {}\n',
        }),
        isEmpty,
      );
    });

    test('a package: uri keeps its dot segments unnormalised', () {
      expect(
        run(<String, String>{
          barrel: "export 'package:foo/src/sub/../a.dart';\n",
          src: '/// A.\nclass A {}\n',
        }),
        <String>['$src:1 $unexported'],
      );
    });

    test('a package: uri with a doubled slash does not resolve', () {
      expect(
        run(<String, String>{
          barrel: "export 'package:foo//src/a.dart';\n",
          src: '/// A.\nclass A {}\n',
        }),
        <String>['$src:1 $unexported'],
      );
    });

    test('a package: uri of another package does not resolve', () {
      expect(
        run(<String, String>{
          barrel: "export 'package:bar/src/a.dart';\n",
          'packages/bar/lib/src/a.dart': '/// A.\nclass A {}\n',
        }),
        <String>['packages/bar/lib/src/a.dart:1 $unexported'],
      );
    });

    test('a package: uri without a slash does not resolve', () {
      expect(
        run(<String, String>{
          barrel: "export 'package:foo';\n",
          src: '/// A.\nclass A {}\n',
        }),
        <String>['$src:1 $unexported'],
      );
    });

    test('a package: uri of a tool/ package resolves into its lib', () {
      expect(
        run(<String, String>{
          'tool/foo/lib/foo.dart': "export 'package:foo/src/a.dart';\n",
          'tool/foo/lib/src/a.dart': '/// A.\nclass A {}\n',
        }),
        isEmpty,
      );
    });

    test('a relative uri without dot segments resolves beside its file', () {
      expect(
        run(<String, String>{
          barrel: "export 'src/sub/x.dart';\n",
          'packages/foo/lib/src/sub/x.dart': "export 'y.dart';\n",
          'packages/foo/lib/src/sub/y.dart': '/// Y.\nclass Y {}\n',
        }),
        isEmpty,
      );
    });

    test('a relative uri with .. resolves through the parent directory', () {
      expect(
        run(<String, String>{
          barrel: "export 'src/sub/x.dart';\n",
          'packages/foo/lib/src/sub/x.dart': "export '../a.dart';\n",
          src: '/// A.\nclass A {}\n',
        }),
        isEmpty,
      );
    });

    test('an export that climbs to a root-level file is not followed', () {
      expect(
        run(<String, String>{
          barrel: "export '../../../z.dart';\n",
          'z.dart': "export 'packages/foo/lib/src/a.dart';\n",
          src: '/// A.\nclass A {}\n',
        }),
        <String>['$src:1 $unexported'],
      );
    });

    test('a file at the repo root resolves a package: uri to nothing', () {
      expect(
        run(<String, String>{
          barrel: "export '../../../lib/a.dart';\n",
          'lib/a.dart': "export 'package:foo/src/a.dart';\n",
          src: '/// A.\nclass A {}\n',
        }),
        <String>['$src:1 $unexported'],
      );
    });
  });

  test('follows the uri of a conditional export configuration', () {
    expect(
      run(<String, String>{
        barrel: "export 'src/a.dart' if (dart.library.io) 'src/b.dart';\n",
        src: '/// A.\nclass A {}\n',
        'packages/foo/lib/src/b.dart': '/// B.\nclass B {}\n',
      }),
      isEmpty,
    );
  });

  group('mayReport gate (needs the new hook)', () {
    final CommentsRule r = CommentsRule();
    test('true only when the source holds // or /*', () {
      expect(r.mayReport(src, 'int x = 1;'), isFalse);
      expect(r.mayReport(src, "const u = 'a/b';"), isFalse);
      expect(r.mayReport(src, ''), isFalse);
      expect(r.mayReport(src, 'int x = 1; // a'), isTrue);
      expect(r.mayReport(src, '/* a */'), isTrue);
      expect(r.mayReport(src, "const u = 'https://x';"), isTrue);
    });
  });
}
