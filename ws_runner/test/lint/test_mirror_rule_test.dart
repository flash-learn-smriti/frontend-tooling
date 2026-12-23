import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  final Map<String, String> lib = <String, String>{
    'packages/a/lib/src/data/a_repository.dart': '',
    'packages/a/lib/a.dart': '',
    'packages/a/lib/src/pages/a_page/a_page.dart': '',
    'packages/a/lib/src/bloc/b_bloc/bloc.dart': '',
  };
  List<String> run(String path, [String src = 'void main() {}\n']) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      TestMirrorRule(),
    ]).run(<String, String>{path: src}, workspace: () => lib))
      '${v.line} ${v.message}',
  ];

  test(
    'passes tests that mirror a lib file, a part of one, or a directory',
    () {
      for (final String t in <String>[
        'packages/a/test/src/data/a_repository_test.dart',
        'packages/a/test/data/a_repository_test.dart',
        'packages/a/test/src/data/a_repository_fetch_test.dart',
        'packages/a/test/a_test.dart',
        'packages/a/test/src/pages/a_page_test.dart',
        'packages/a/test/src/bloc/b_bloc/load_test.dart',
      ]) {
        expect(run(t), isEmpty, reason: t);
      }
    },
  );

  test('exempts support, harness, e2e, integration, drift and goldens', () {
    for (final String t in <String>[
      'packages/a/test/support/x_test.dart',
      'packages/a/test/harness/x_test.dart',
      'tool/b/test/e2e/x_test.dart',
      'apps/c/test/integration/x_test.dart',
      'packages/a/test/drift/x_test.dart',
      'packages/a/test/src/x_golden_test.dart',
    ]) {
      expect(run(t), isEmpty, reason: t);
    }
  });

  test('exempts boundary tests', () {
    expect(run('packages/foo/test/boundary/deck_flow_test.dart'), isEmpty);
  });

  test('exempts nested boundary directories', () {
    expect(run('packages/foo/test/boundary/deck/create_test.dart'), isEmpty);
  });

  test('flags an orphan at main, naming the expected file', () {
    expect(
      run(
        'packages/a/test/src/data/b_test.dart',
        "import 'x';\n\nvoid main() {}\n",
      ),
      <Matcher>[
        startsWith(
          '3 mirrors no lib file; expected `packages/a/lib/src/data/b.dart`',
        ),
      ],
    );
  });

  group('pinned behaviour', () {
    test('reports nothing for a lib file or a non-test path', () {
      for (final String t in <String>[
        'packages/a/lib/src/data/a_repository.dart',
        'packages/a/lib/a.dart',
        'packages/a/test/notes.md',
        'packages/a/test/x.dart',
      ]) {
        expect(run(t), isEmpty, reason: t);
      }
    });

    test('reports at line 1 when the test has no main', () {
      expect(
        run('packages/a/test/src/data/b_test.dart', '// none\n'),
        <Matcher>[startsWith('1 mirrors no lib file')],
      );
    });

    test('reports at an indented Future<void> main on a later line', () {
      expect(
        run(
          'packages/a/test/src/data/b_test.dart',
          'import "x";\n\n  Future<void> main() async {}\n',
        ),
        <Matcher>[startsWith('3 mirrors no lib file')],
      );
    });
  });

  group('gating hooks (need LintRule.reportsOn)', () {
    test('reportsOn is true only for a test path the rule parses', () {
      final TestMirrorRule r = TestMirrorRule();
      expect(r.reportsOn('packages/a/test/src/b_test.dart'), isTrue);
      expect(r.reportsOn('tool/a/test/b_test.dart'), isTrue);
      expect(r.reportsOn('packages/a/lib/src/b.dart'), isFalse);
      expect(r.reportsOn('packages/a/test/notes.md'), isFalse);
    });

    test('a lib-file target does not read the workspace', () {
      int calls = 0;
      final List<LintViolation> v = LintEngine(<LintRule>[TestMirrorRule()])
          .run(
            <String, String>{'packages/a/lib/src/x.dart': ''},
            workspace: () {
              calls++;
              return lib;
            },
          );
      expect(v, isEmpty);
      expect(calls, 0);
    });

    test('a test target still reads the workspace once', () {
      int calls = 0;
      LintEngine(<LintRule>[TestMirrorRule()]).run(
        <String, String>{'packages/a/test/src/data/b_test.dart': ''},
        workspace: () {
          calls++;
          return lib;
        },
      );
      expect(calls, 1);
    });
  });
}
