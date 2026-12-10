import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  List<String> run(Map<String, String> s) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      IoConditionalRule(),
    ]).run(s))
      '${v.path}:${v.line} ${v.message.split(';').first}',
  ];

  test('passes an _io.dart file reached by a conditional import', () {
    expect(
      run(<String, String>{
        'packages/a/lib/src/p.dart':
            "export 'p_stub.dart' if (dart.library.io) 'p_io.dart';\n",
        'packages/a/lib/src/p_io.dart': "import 'dart:io';\n",
      }),
      isEmpty,
    );
  });

  test('a conditional import in another package file reaches the target', () {
    expect(
      LintEngine(<LintRule>[IoConditionalRule()]).run(
        <String, String>{'packages/a/lib/src/p_io.dart': "import 'dart:io';\n"},
        workspace: () => <String, String>{
          'packages/b/lib/b.dart': "export 'x.dart' if (dart.library.io) 'package:a/src/p_io.dart';\n",
          'packages/b/lib/c.dart':
              "export 'x.dart' if (dart.library.io) 'c.dart';\n",
        },
      ),
      isEmpty,
    );
  });

  test('flags dart:io outside an _io.dart file and an unreached _io.dart', () {
    expect(
      run(<String, String>{
        'packages/a/lib/src/a.dart': "import 'dart:io';\n",
        'packages/a/lib/src/b_io.dart': "\nimport 'dart:io';\n",
      }),
      <String>[
        "packages/a/lib/src/a.dart:1 `import 'dart:io'` outside a `*_io.dart` file",
        'packages/a/lib/src/b_io.dart:2 no conditional import reaches this file',
      ],
    );
  });

  test('skips native-only packages and code outside packages/*/lib', () {
    final IoConditionalRule r = IoConditionalRule();
    expect(r.appliesTo('apps/smriti/lib/a.dart'), isFalse);
    expect(
      run(<String, String>{
        for (final String p in nativeOnlyPackages)
          'packages/$p/lib/a.dart': "import 'dart:io';\n",
      }),
      isEmpty,
    );
  });

  group('pinned behaviour', () {
    test('a lib file without dart:io reports nothing', () {
      expect(
        run(<String, String>{
          'packages/a/lib/src/a.dart': "import 'dart:async';\n",
          'packages/a/lib/src/b_io.dart': "import 'dart:async';\n",
        }),
        isEmpty,
      );
    });

    test('a dart:io export or part is not an import violation', () {
      expect(
        run(<String, String>{
          'packages/a/lib/src/a.dart': "export 'dart:io';\n",
        }),
        isEmpty,
      );
    });
  });

  group('gating hooks (need LintRule.mayReport)', () {
    test('mayReport needs dart:io in the source', () {
      final IoConditionalRule r = IoConditionalRule();
      const String path = 'packages/a/lib/src/a.dart';
      expect(r.mayReport(path, "import 'dart:io';\n"), isTrue);
      expect(r.mayReport(path, "import 'dart:async';\n"), isFalse);
    });

    test('a lib file without dart:io does not read the workspace', () {
      int calls = 0;
      LintEngine(<LintRule>[IoConditionalRule()]).run(
        <String, String>{'packages/a/lib/src/a.dart': 'class A {}\n'},
        workspace: () {
          calls++;
          return <String, String>{};
        },
      );
      expect(calls, 0);
    });
  });
}
