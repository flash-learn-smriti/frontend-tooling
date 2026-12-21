import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kDeclared = '''
tags:
  golden:
    description: golden image tests
''';

const String _kTaggedTest = '''
import 'package:test/test.dart';

void main() {
  test('a', () {}, tags: <String>['golden']);
}
''';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    GoldenConfigRule(),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  group('GoldenConfigRule', () {
    test('has its id and guide', () {
      final GoldenConfigRule rule = GoldenConfigRule();
      expect(rule.id, 'smriti/golden-config');
      expect(rule.guide, 'docs/guides/testing.md#Goldens');
      expect(rule.crossFile, isTrue);
    });

    test('flags a golden-tagged test when dart_test.yaml is missing', () {
      expect(
        _run(<String, String>{'packages/a/test/x_test.dart': _kTaggedTest}),
        <String>[
          'packages/a/test/x_test.dart:4 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('flags when dart_test.yaml declares other tags only', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': 'tags:\n  slow:\n    timeout: 2x\n',
        }),
        <String>[
          'packages/a/test/x_test.dart:4 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('flags when dart_test.yaml has no tags section', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': 'platforms: [vm]\n',
        }),
        hasLength(1),
      );
    });

    test('flags when dart_test.yaml is empty', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': '',
        }),
        hasLength(1),
      );
    });

    test('passes when dart_test.yaml declares the golden tag', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': _kDeclared,
        }),
        isEmpty,
      );
    });

    test('passes when the golden tag has no body', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': 'tags:\n  golden:\n',
        }),
        isEmpty,
      );
    });

    test('passes a test file that uses no golden tag', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart':
              "void main() { test('a', () {}, tags: <String>['slow']); }\n",
        }),
        isEmpty,
      );
    });

    test("recognises tags: ['golden'] without a type argument", () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart':
              "void main() {\n  test('a', () {}, tags: ['golden']);\n}\n",
        }),
        <String>[
          'packages/a/test/x_test.dart:2 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test("recognises tags: 'golden' as a single string", () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart':
              "void main() {\n  test('a', () {}, tags: 'golden');\n}\n",
        }),
        <String>[
          'packages/a/test/x_test.dart:2 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('recognises double-quoted golden', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': 'void main() {\n  test("a", () {}, tags: <String>["golden"]);\n}\n',
        }),
        hasLength(1),
      );
    });

    test('recognises a @Tags library annotation', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart':
              "@Tags(<String>['golden'])\nlibrary;\n\nvoid main() {}\n",
        }),
        <String>[
          'packages/a/test/x_test.dart:1 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart':
              "@Tags(['golden'])\nlibrary;\n\nvoid main() {}\n",
        }),
        hasLength(1),
      );
    });

    test('recognises golden among several tags', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': "void main() {\n  test('a', () {}, tags: <String>['slow', 'golden']);\n}\n",
        }),
        hasLength(1),
      );
    });

    test('reports only the first golden line of a file', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': "void main() {\n  test('a', () {}, tags: 'golden');\n  test('b', () {}, tags: 'golden');\n}\n",
        }),
        <String>[
          'packages/a/test/x_test.dart:2 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('ignores the word golden outside a tag list', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': "void main() {\n  test('golden', () {});\n  const String s = 'golden';\n}\n",
        }),
        isEmpty,
      );
    });

    test('checks each package against its own dart_test.yaml', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': _kDeclared,
          'packages/b/test/y_test.dart': _kTaggedTest,
          'packages/b/dart_test.yaml': 'tags:\n  slow:\n',
          'packages/c/test/z_test.dart': _kTaggedTest,
        }),
        <String>[
          'packages/b/test/y_test.dart:4 tagged golden but packages/b/dart_test.yaml does not declare the golden tag',
          'packages/c/test/z_test.dart:4 tagged golden but packages/c/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test("uses the dart_test.yaml of the test file's own directory", () {
      expect(
        _run(<String, String>{
          'packages/a/test/widgets/x_test.dart': _kTaggedTest,
          'packages/a/dart_test.yaml': _kDeclared,
        }),
        isEmpty,
      );
      expect(
        _run(<String, String>{
          'packages/a/test/widgets/x_test.dart': _kTaggedTest,
        }),
        <String>[
          'packages/a/test/widgets/x_test.dart:4 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('works for an app directory', () {
      expect(
        _run(<String, String>{'apps/smriti/test/x_test.dart': _kTaggedTest}),
        <String>[
          'apps/smriti/test/x_test.dart:4 tagged golden but apps/smriti/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('ignores golden tags outside test directories', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/src/x.dart': "const List<String> t = <String>['golden'];\nvoid f() { x(tags: 'golden'); }\n",
        }),
        isEmpty,
      );
    });
  });

  test(
    'tool/ packages are skipped: their tests hold golden tags as fixture text',
    () {
      expect(
        LintEngine(<LintRule>[GoldenConfigRule()]).run(<String, String>{
          'tool/ws_runner/test/lint/x_test.dart':
              "  tags: <String>['golden'],\n",
        }),
        isEmpty,
      );
    },
  );

  group('pinned behaviour', () {
    test('a golden tag on a later line of a multi-line list is not seen', () {
      const String src =
          "void main() {\n  test('a', () {}, tags: <String>[\n    'x',\n    'golden',\n  ]);\n}\n";
      expect(
        _run(<String, String>{'packages/a/test/x_test.dart': src}),
        isEmpty,
      );
    });

    test('a tags line that holds golden after another tag is reported', () {
      const String src =
          "void main() {\n  test('a', () {}, tags: <String>['x', 'golden']);\n}\n";
      expect(
        _run(<String, String>{'packages/a/test/x_test.dart': src}),
        <String>[
          'packages/a/test/x_test.dart:2 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('a @Tags annotation is reported at its line', () {
      const String src = "@Tags(<String>['golden'])\nlibrary;\n";
      expect(
        _run(<String, String>{'packages/a/test/x_test.dart': src}),
        <String>[
          'packages/a/test/x_test.dart:1 tagged golden but packages/a/dart_test.yaml does not declare the golden tag',
        ],
      );
    });

    test('a test file without golden reports nothing', () {
      expect(
        _run(<String, String>{
          'packages/a/test/x_test.dart': "void main() { test('a', () {}); }\n",
        }),
        isEmpty,
      );
    });

    test('a workspace dart_test.yaml declaring golden silences a target', () {
      expect(
        LintEngine(<LintRule>[GoldenConfigRule()]).run(
          <String, String>{'packages/a/test/x_test.dart': _kTaggedTest},
          workspace: () => <String, String>{
            'packages/a/dart_test.yaml': _kDeclared,
          },
        ),
        isEmpty,
      );
    });
  });

  group('gating hooks (need LintRule.mayReport)', () {
    test('mayReport needs the literal golden in the source', () {
      final GoldenConfigRule r = GoldenConfigRule();
      const String path = 'packages/a/test/x_test.dart';
      expect(r.mayReport(path, _kTaggedTest), isTrue);
      expect(r.mayReport(path, 'void main() {}\n'), isFalse);
    });

    test('a test file without golden does not read the workspace', () {
      int calls = 0;
      final List<LintViolation> v = LintEngine(<LintRule>[GoldenConfigRule()])
          .run(
            <String, String>{'packages/a/test/x_test.dart': 'void main() {}\n'},
            workspace: () {
              calls++;
              return <String, String>{};
            },
          );
      expect(v, isEmpty);
      expect(calls, 0);
    });

    test('a tagged test still reads the workspace once', () {
      int calls = 0;
      LintEngine(<LintRule>[GoldenConfigRule()]).run(
        <String, String>{'packages/a/test/x_test.dart': _kTaggedTest},
        workspace: () {
          calls++;
          return <String, String>{};
        },
      );
      expect(calls, 1);
    });
  });
}
