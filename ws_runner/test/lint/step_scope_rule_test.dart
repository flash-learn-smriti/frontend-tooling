import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String kTest = 'packages/foo/test/a_test.dart';
const String kIntegration = 'apps/smriti/integration_test/flow_test.dart';
const String kNested = 'packages/foo/test/nested/a_test.dart';
const String kLib = 'packages/foo/lib/src/a.dart';

ChangedLine _line(int line, [String text = 'x']) =>
    ChangedLine(line: line, text: text, hunk: 0);

String _editMessage(String path) =>
    "edits existing test `$path`, which the step doesn't list in tests:, "
    'files: or goldens:';

String _dontMessage(String path) =>
    "the step's Don't list forbids changing `$path`";

List<LintViolation> _run(List<FileChange> files, {StepAllowances? step}) =>
    const StepScopeRule().check(
      ChangeSet(base: 'origin/dev', files: files, step: step),
    );

List<String> _check(List<FileChange> files, {StepAllowances? step}) => <String>[
  for (final LintViolation v in _run(files, step: step))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  group('StepScopeRule identity', () {
    test('has the rule id and guide', () {
      const StepScopeRule rule = StepScopeRule();
      expect(rule.id, 'smriti/step-scope');
      expect(rule.guide, 'docs/guides/planning.md#Step files');
    });

    test("covers the Files and Don't lists phrase", () {
      expect(
        const StepScopeRule().covers,
        equals(<String>['smriti/step-scope', "Files and Don't lists"]),
      );
    });

    test('appears in the default change rules', () {
      expect(
        defaultChangeRules().map((ChangeRule r) => r.id),
        contains('smriti/step-scope'),
      );
    });
  });

  group('StepScopeRule flags', () {
    test('an existing test edited but not listed, at its first added line', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            added: <ChangedLine>[_line(9), _line(12)],
            removed: <ChangedLine>[_line(4)],
          ),
        ], step: const StepAllowances()),
        <String>['$kTest:9 ${_editMessage(kTest)}'],
      );
    });

    test(
      'an edited test with only removed lines, at the first removed line',
      () {
        expect(
          _check(<FileChange>[
            FileChange(path: kTest, removed: <ChangedLine>[_line(4), _line(6)]),
          ], step: const StepAllowances()),
          <String>['$kTest:4 ${_editMessage(kTest)}'],
        );
      },
    );

    test('an edited test with no changed lines, at line 1', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: kTest),
        ], step: const StepAllowances()),
        <String>['$kTest:1 ${_editMessage(kTest)}'],
      );
    });

    test('an edited integration test that is not listed', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kIntegration, added: <ChangedLine>[_line(3)]),
        ], step: const StepAllowances()),
        <String>['$kIntegration:3 ${_editMessage(kIntegration)}'],
      );
    });

    test('an edited test the step lists only for another file', () {
      expect(
        _check(
          <FileChange>[
            FileChange(path: kTest, added: <ChangedLine>[_line(2)]),
          ],
          step: const StepAllowances(
            testFiles: <String>['packages/foo/test/b_test.dart'],
          ),
        ),
        <String>['$kTest:2 ${_editMessage(kTest)}'],
      );
    });

    test("a file under a Don't path", () {
      expect(
        _check(<FileChange>[
          const FileChange(path: kLib),
        ], step: const StepAllowances(dontPaths: <String>[kLib])),
        <String>['$kLib:1 ${_dontMessage(kLib)}'],
      );
    });

    test("a created file under a Don't directory", () {
      const String path = 'packages/foo/lib/gen/x.dart';
      expect(
        _check(
          <FileChange>[const FileChange(path: path, created: true)],
          step: const StepAllowances(
            dontPaths: <String>['packages/foo/lib/gen/'],
          ),
        ),
        <String>['$path:1 ${_dontMessage(path)}'],
      );
    });

    test("a deleted file under a Don't path", () {
      expect(
        _check(<FileChange>[
          const FileChange(path: kLib, deleted: true),
        ], step: const StepAllowances(dontPaths: <String>[kLib])),
        <String>['$kLib:1 ${_dontMessage(kLib)}'],
      );
    });

    test("both violations for a listed-nowhere test under a Don't path", () {
      expect(
        _check(<FileChange>[
          FileChange(path: kTest, added: <ChangedLine>[_line(5)]),
        ], step: const StepAllowances(dontPaths: <String>[kTest])),
        <String>[
          '$kTest:5 ${_editMessage(kTest)}',
          '$kTest:1 ${_dontMessage(kTest)}',
        ],
      );
    });
  });

  group('StepScopeRule passes', () {
    test('without a step', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kTest, added: <ChangedLine>[_line(1)]),
        ]),
        isEmpty,
      );
    });

    test('an edited test listed under files', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kTest, added: <ChangedLine>[_line(1)]),
        ], step: const StepAllowances(files: <String>[kTest])),
        isEmpty,
      );
    });

    test('an edited test listed under tests', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kTest, added: <ChangedLine>[_line(1)]),
        ], step: const StepAllowances(testFiles: <String>[kTest])),
        isEmpty,
      );
    });

    test('an edited test listed under goldens', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kTest, added: <ChangedLine>[_line(1)]),
        ], step: const StepAllowances(goldens: <String>[kTest])),
        isEmpty,
      );
    });

    test('a created test file', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            created: true,
            added: <ChangedLine>[_line(1)],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('a deleted test file', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            deleted: true,
            removed: <ChangedLine>[_line(1)],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('an edited non-test file under test/', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: 'packages/foo/test/helper.dart'),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test("an edited lib file that is not under a Don't path", () {
      expect(
        _check(
          <FileChange>[const FileChange(path: kLib)],
          step: const StepAllowances(
            dontPaths: <String>['packages/foo/lib/gen/', 'packages/bar/x.dart'],
          ),
        ),
        isEmpty,
      );
    });

    test("a file whose name only shares a prefix with a Don't file", () {
      expect(
        _check(<FileChange>[
          const FileChange(path: 'packages/foo/lib/src/a.dart.bak'),
        ], step: const StepAllowances(dontPaths: <String>[kLib])),
        isEmpty,
      );
    });
  });

  group('StepScopeRule test detection', () {
    test('a _test.dart file outside test directories is not a test', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: 'packages/foo/lib/src/a_test.dart',
            added: <ChangedLine>[_line(2)],
          ),
          FileChange(
            path: 'packages/foo/tool/a_test.dart',
            added: <ChangedLine>[_line(3)],
          ),
          FileChange(path: 'tool/a_test.dart', added: <ChangedLine>[_line(5)]),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('an unlisted test under a root-level test/ is flagged', () {
      expect(
        _check(<FileChange>[
          FileChange(path: 'test/a_test.dart', added: <ChangedLine>[_line(4)]),
        ], step: const StepAllowances()),
        <String>['test/a_test.dart:4 ${_editMessage('test/a_test.dart')}'],
      );
    });

    test('an unlisted test under test/ is flagged at its first added line', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kNested, added: <ChangedLine>[_line(4), _line(9)]),
        ], step: const StepAllowances()),
        <String>['$kNested:4 ${_editMessage(kNested)}'],
      );
    });
  });

  group('StepScopeRule refactor steps', () {
    test('an edited test that is not listed is allowed', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kTest, added: <ChangedLine>[_line(9)]),
        ], step: const StepAllowances(refactor: true)),
        isEmpty,
      );
    });

    test('an edited integration test that is not listed is allowed', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kIntegration, added: <ChangedLine>[_line(3)]),
        ], step: const StepAllowances(refactor: true)),
        isEmpty,
      );
    });

    test('an edited test listed for another file is allowed', () {
      expect(
        _check(
          <FileChange>[
            FileChange(path: kTest, removed: <ChangedLine>[_line(2)]),
          ],
          step: const StepAllowances(
            refactor: true,
            testFiles: <String>['packages/foo/test/b_test.dart'],
          ),
        ),
        isEmpty,
      );
    });

    test("a lib file under a Don't path is still flagged", () {
      expect(
        _check(
          <FileChange>[const FileChange(path: kLib)],
          step: const StepAllowances(refactor: true, dontPaths: <String>[kLib]),
        ),
        <String>['$kLib:1 ${_dontMessage(kLib)}'],
      );
    });

    test(
      "an existing test under a Don't path is flagged only for the Don't list",
      () {
        expect(
          _check(
            <FileChange>[
              FileChange(path: kTest, added: <ChangedLine>[_line(5)]),
            ],
            step: const StepAllowances(
              refactor: true,
              dontPaths: <String>[kTest],
            ),
          ),
          <String>['$kTest:1 ${_dontMessage(kTest)}'],
        );
      },
    );
  });

  group('StepScopeRule double swaps', () {
    const String base = '''
import 'package:bloc_test/bloc_test.dart';

class MockFooBloc extends MockBloc<FooEvent, FooState>
    implements FooBloc {}

void main() {}
''';

    test('an unlisted test that only swaps a double for an import passes', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            baseSource: base,
            removed: <ChangedLine>[
              _line(1, "import 'package:bloc_test/bloc_test.dart';"),
              _line(
                3,
                'class MockFooBloc extends MockBloc<FooEvent, FooState>',
              ),
              _line(4, '    implements FooBloc {}'),
            ],
            added: <ChangedLine>[
              _line(1, "import '../support/mock_foo_bloc.dart';"),
            ],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('an unlisted test that also edits a test body is flagged', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            baseSource: base,
            removed: <ChangedLine>[
              _line(
                3,
                'class MockFooBloc extends MockBloc<FooEvent, FooState>',
              ),
              _line(4, '    implements FooBloc {}'),
              _line(6, 'void main() {}'),
            ],
          ),
        ], step: const StepAllowances()),
        <String>['$kTest:3 ${_editMessage(kTest)}'],
      );
    });
  });

  group('StepScopeRule removed cases', () {
    const String base = '''
import 'package:test/test.dart';
import 'helper.dart';

void main() {
  setUp(() {
    stubAll();
  });

  group('search', () {
    test('finds a deck', () {
      expect(find(), 1);
    });
  });

  test('a readFailure is captured with exception '
      'storage.readFailure', () {
    expect(read(), 2);
  });

  test('keeps recent queries', () {
    expect(recent(), 3);
    expect(cap(), 4);
  });
}
''';

    List<ChangedLine> lines(List<int> numbers) => <ChangedLine>[
      for (final int n in numbers) _line(n, base.split('\n')[n - 1]),
    ];

    StepAllowances removes(List<String> tests) => StepAllowances(tests: tests);

    test(
      'an unlisted test that only removes listed groups and cases passes',
      () {
        expect(
          _check(
            <FileChange>[
              FileChange(
                path: kTest,
                baseSource: base,
                removed: lines(<int>[
                  2,
                  3,
                  5,
                  6,
                  7,
                  8,
                  9,
                  10,
                  11,
                  12,
                  13,
                  14,
                  15,
                  16,
                  17,
                  18,
                  19,
                ]),
              ),
            ],
            step: removes(<String>[
              'search',
              'a readFailure is captured with exception ',
            ]),
          ),
          isEmpty,
        );
      },
    );

    test(
      'an unlisted test that removes a listed case and adds a line is flagged',
      () {
        expect(
          _check(<FileChange>[
            FileChange(
              path: kTest,
              baseSource: base,
              removed: lines(<int>[10, 11, 12, 13, 14]),
              added: <ChangedLine>[_line(10, "  test('new', () {});")],
            ),
          ], step: removes(<String>['search'])),
          <String>['$kTest:10 ${_editMessage(kTest)}'],
        );
      },
    );

    test('an unlisted test that also drops an assertion from a kept case is flagged', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            baseSource: base,
            removed: lines(<int>[10, 11, 12, 13, 14, 21]),
          ),
        ], step: removes(<String>['search'])),
        <String>['$kTest:10 ${_editMessage(kTest)}'],
      );
    });

    test('an unlisted test that edits the body of a listed case it keeps is flagged', () {
      expect(
        _check(
          <FileChange>[
            FileChange(
              path: kTest,
              baseSource: base,
              removed: lines(<int>[17]),
            ),
          ],
          step: removes(<String>['a readFailure is captured with exception ']),
        ),
        <String>['$kTest:17 ${_editMessage(kTest)}'],
      );
    });

    test('an unlisted test that removes only unlisted code is flagged', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kTest,
            baseSource: base,
            removed: lines(<int>[6, 7, 8]),
          ),
        ], step: removes(<String>['search'])),
        <String>['$kTest:6 ${_editMessage(kTest)}'],
      );
    });
  });

  group('StepScopeRule violation shape', () {
    test('carries the rule id, guide, path and line', () {
      final List<LintViolation> v = _run(<FileChange>[
        FileChange(path: kTest, added: <ChangedLine>[_line(7)]),
      ], step: const StepAllowances());
      expect(v, hasLength(1));
      expect(v.single.rule, 'smriti/step-scope');
      expect(v.single.guide, 'docs/guides/planning.md#Step files');
      expect(v.single.path, kTest);
      expect(v.single.line, 7);
    });
  });

  group('StepScopeRule with tests an earlier chain step created', () {
    const String base = """
void main() {
  test('first', () {
    expect(1, 1);
  });

  test('second', () {
    expect(2, 2);
  });
}
""";
    const StepAllowances step = StepAllowances(
      chainTests: <String, List<String>>{
        kTest: <String>['first', 'second'],
      },
    );

    List<String> run(FileChange file) => _check(<FileChange>[file], step: step);

    test('accepts an edit that only adds a case', () {
      expect(
        run(
          FileChange(
            path: kTest,
            baseSource: base,
            added: <ChangedLine>[_line(9, "  test('third', () {});")],
          ),
        ),
        isEmpty,
      );
    });

    test('accepts an edit to lines outside the earlier cases', () {
      expect(
        run(
          FileChange(
            path: kTest,
            baseSource: "import 'a.dart';\n$base",
            removed: <ChangedLine>[_line(1, "import 'a.dart';")],
            added: <ChangedLine>[_line(1, "import 'b.dart';")],
          ),
        ),
        isEmpty,
      );
    });

    test('flags an edit that changes a line inside an earlier case', () {
      expect(
        run(
          FileChange(
            path: kTest,
            baseSource: base,
            removed: <ChangedLine>[_line(3, '    expect(1, 1);')],
            added: <ChangedLine>[_line(3, '    expect(1, isNotNull);')],
          ),
        ),
        <String>['$kTest:3 ${_editMessage(kTest)}'],
      );
    });

    test('flags an edit that removes an earlier case', () {
      expect(
        run(
          FileChange(
            path: kTest,
            baseSource: base,
            removed: <ChangedLine>[
              _line(6, "  test('second', () {"),
              _line(7, '    expect(2, 2);'),
              _line(8, '  });'),
            ],
          ),
        ),
        <String>['$kTest:6 ${_editMessage(kTest)}'],
      );
    });

    test('flags an edit to a test file no earlier step created', () {
      expect(
        run(
          FileChange(
            path: 'packages/foo/test/b_test.dart',
            baseSource: base,
            added: <ChangedLine>[_line(9, "  test('third', () {});")],
          ),
        ),
        <String>[
          'packages/foo/test/b_test.dart:9 ${_editMessage('packages/foo/test/b_test.dart')}',
        ],
      );
    });
  });
}
