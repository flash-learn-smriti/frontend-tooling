import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kPath = 'packages/foo/test/a_test.dart';

ChangedLine _line(int line, String text, {int hunk = 0}) =>
    ChangedLine(line: line, text: text, hunk: hunk);

String _message(String name) =>
    'test "$name" was deleted; restore it, or list it under the step\'s '
    'removes.tests';

List<String> _check(List<FileChange> files, {StepAllowances? step}) => <String>[
  for (final LintViolation v in const DeletedTestsRule().check(
    ChangeSet(base: 'origin/dev', files: files, step: step),
  ))
    '${v.path}:${v.line} ${v.message}',
];

FileChange _removed(
  List<ChangedLine> removed, {
  String path = _kPath,
  List<ChangedLine> added = const <ChangedLine>[],
  bool deleted = false,
}) => FileChange(path: path, removed: removed, added: added, deleted: deleted);

void main() {
  group('DeletedTestsRule identity', () {
    test('has the rule id and guide', () {
      const DeletedTestsRule rule = DeletedTestsRule();
      expect(rule.id, 'smriti/deleted-tests');
      expect(rule.guide, 'docs/guides/testing.md#Lint rules');
    });

    test('appears in the default change rules', () {
      expect(
        defaultChangeRules().map((ChangeRule r) => r.id),
        contains('smriti/deleted-tests'),
      );
    });
  });

  group('DeletedTestsRule flags', () {
    test('a removed test with a single-quoted name at its base line', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(12, "  test('adds numbers', () {")]),
        ]),
        <String>['$_kPath:12 ${_message('adds numbers')}'],
      );
    });

    test('a removed test whose name continues in adjacent literals', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(4, "  test('adds two ' 'numbers '"),
            _line(5, "      'in order', () {"),
          ]),
        ]),
        <String>['$_kPath:4 ${_message('adds two numbers in order')}'],
      );
    });

    test('a removed test with a double-quoted name', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(3, '  test("adds numbers", () {')]),
        ]),
        <String>['$_kPath:3 ${_message('adds numbers')}'],
      );
    });

    test('testWidgets, group, goldenTest and blocTest declarations', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(1, "  testWidgets('renders', (tester) async {"),
            _line(2, "  group('Foo', () {"),
            _line(3, "  goldenTest('looks right', fileName: 'x',"),
            _line(4, "  blocTest<FooBloc, FooState>('emits one', build: x,"),
          ]),
        ]),
        <String>[
          '$_kPath:1 ${_message('renders')}',
          '$_kPath:2 ${_message('Foo')}',
          '$_kPath:3 ${_message('looks right')}',
          '$_kPath:4 ${_message('emits one')}',
        ],
      );
    });

    test('files under integration_test/', () {
      const String path = 'apps/smriti/integration_test/flow_test.dart';
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(7, "test('boots', () {")], path: path),
        ]),
        <String>['$path:7 ${_message('boots')}'],
      );
    });

    test('every test of a deleted file', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(5, "test('one', () {"),
            _line(9, "test('two', () {"),
          ], deleted: true),
        ]),
        <String>[
          '$_kPath:5 ${_message('one')}',
          '$_kPath:9 ${_message('two')}',
        ],
      );
    });

    test('when the step allows a different name', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(2, "test('one', () {")]),
        ], step: const StepAllowances(tests: <String>['other'])),
        <String>['$_kPath:2 ${_message('one')}'],
      );
    });

    test('when an added line only mentions the name in a string', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[_line(2, "test('one', () {")],
            added: <ChangedLine>[_line(2, "  final n = 'one';")],
          ),
        ]),
        <String>['$_kPath:2 ${_message('one')}'],
      );
    });
  });

  group('DeletedTestsRule passes', () {
    test('an empty change set', () {
      expect(_check(<FileChange>[]), isEmpty);
    });

    test('removed lines that declare no test', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(1, '  expect(a, b);'),
            _line(2, "  print('test(\"x\")');"),
          ]),
        ]),
        isEmpty,
      );
    });

    test('a declaration without a string-literal first argument', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(1, '  test(name, () {'),
            _line(2, '  group(Foo, () {'),
          ]),
        ]),
        isEmpty,
      );
    });

    test('a declaration whose name sits on the next line', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(1, '  test(')]),
        ]),
        isEmpty,
      );
    });

    test('Dart files outside test/ and integration_test/', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(1, "test('x', () {"),
          ], path: 'packages/foo/lib/src/a.dart'),
        ]),
        isEmpty,
      );
    });

    test('non-Dart files under test/', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(1, "test('x', () {"),
          ], path: 'packages/foo/test/notes.md'),
        ]),
        isEmpty,
      );
    });

    test('a test re-added with the same name in the same file', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[_line(4, "  test('adds', () {")],
            added: <ChangedLine>[_line(4, "  test('adds', () async {")],
          ),
        ]),
        isEmpty,
      );
    });

    test('a test moved to another file', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(4, "test('adds', () {")], deleted: true),
          FileChange(
            path: 'packages/foo/test/b_test.dart',
            created: true,
            added: <ChangedLine>[_line(1, "test('adds', () {")],
          ),
        ]),
        isEmpty,
      );
    });

    test('a test moved with a rename and a different declaration kind', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(4, "group('adds', () {")]),
          FileChange(
            path: 'packages/foo/test/b_test.dart',
            oldPath: _kPath,
            added: <ChangedLine>[
              _line(2, "  testWidgets('adds', (tester) async {"),
            ],
          ),
        ]),
        isEmpty,
      );
    });

    test('a test the step lists under removes.tests', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(1, "test('one', () {"),
            _line(2, "test('two', () {"),
          ]),
        ], step: const StepAllowances(tests: <String>['one', 'two'])),
        isEmpty,
      );
    });

    test('a split name the step lists under removes.tests', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(4, "  test('adds two '"),
            _line(5, "      'numbers', () {"),
          ]),
        ], step: const StepAllowances(tests: <String>['adds two numbers'])),
        isEmpty,
      );
    });

    test('a split name re-added on one line', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[
              _line(4, "  test('adds two '"),
              _line(5, "      'numbers', () {"),
            ],
            added: <ChangedLine>[_line(4, "  test('adds two numbers', () {")],
          ),
        ]),
        isEmpty,
      );
    });

    test('a literal on a removed line that does not follow the name', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(4, "  test('adds',"),
            _line(9, "      'numbers', () {"),
          ]),
        ], step: const StepAllowances(tests: <String>['adds'])),
        isEmpty,
      );
    });

    test('only added tests', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: _kPath,
            added: <ChangedLine>[_line(1, "test('new', () {")],
          ),
        ]),
        isEmpty,
      );
    });
  });

  group('DeletedTestsRule removes.files', () {
    final List<ChangedLine> twoTests = <ChangedLine>[
      _line(5, "test('one', () {"),
      _line(9, "  group('two', () {"),
    ];

    test('accepts every case of a deleted file listed there', () {
      expect(
        _check(<FileChange>[
          _removed(twoTests, deleted: true),
        ], step: const StepAllowances(removesFiles: <String>[_kPath])),
        isEmpty,
      );
    });

    test('still flags a deleted file that is not listed', () {
      expect(
        _check(
          <FileChange>[_removed(twoTests, deleted: true)],
          step: const StepAllowances(removesFiles: <String>['other_test.dart']),
        ),
        <String>[
          '$_kPath:5 ${_message('one')}',
          '$_kPath:9 ${_message('two')}',
        ],
      );
    });

    test('does not accept a listed file that is only edited', () {
      expect(
        _check(<FileChange>[
          _removed(twoTests),
        ], step: const StepAllowances(removesFiles: <String>[_kPath])),
        <String>[
          '$_kPath:5 ${_message('one')}',
          '$_kPath:9 ${_message('two')}',
        ],
      );
    });

    test('accepts only the listed file among several deleted', () {
      const String other = 'packages/foo/test/b_test.dart';
      expect(
        _check(<FileChange>[
          _removed(twoTests, deleted: true),
          _removed(
            <ChangedLine>[_line(1, "test('three', () {")],
            path: other,
            deleted: true,
          ),
        ], step: const StepAllowances(removesFiles: <String>[_kPath])),
        <String>['$other:1 ${_message('three')}'],
      );
    });

    test('accepts a renamed-away file by its old path', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: 'packages/foo/test/b_test.dart',
            oldPath: _kPath,
            removed: twoTests,
            deleted: true,
          ),
        ], step: const StepAllowances(removesFiles: <String>[_kPath])),
        isEmpty,
      );
    });
  });

  group('DeletedTestsRule violation shape', () {
    test('carries the rule id, guide and path', () {
      final List<LintViolation> v = const DeletedTestsRule().check(
        ChangeSet(
          base: 'b',
          files: <FileChange>[
            _removed(<ChangedLine>[_line(8, "test('one', () {")]),
          ],
        ),
      );
      expect(v, hasLength(1));
      expect(v.single.rule, 'smriti/deleted-tests');
      expect(v.single.guide, 'docs/guides/testing.md#Lint rules');
      expect(v.single.path, _kPath);
      expect(v.single.line, 8);
    });
  });

  group('DeletedTestsRule scope and joins', () {
    test('flags a removed test under a top-level test/ directory', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(6, "test('top', () {"),
          ], path: 'test/a_test.dart'),
        ]),
        <String>['test/a_test.dart:6 ${_message('top')}'],
      );
    });

    test('a test re-added in a library file does not keep its name', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(4, "  test('adds', () {")]),
          FileChange(
            path: 'packages/foo/lib/src/a.dart',
            added: <ChangedLine>[_line(1, "test('adds', () {")],
          ),
        ]),
        <String>['$_kPath:4 ${_message('adds')}'],
      );
    });

    test('a call whose literal is not on the next line reads no name', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[_line(1, '  test('), _line(3, "    'adds',")]),
        ]),
        isEmpty,
      );
    });

    test('a split name stops at a gap between its literal lines', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(4, "  test('adds two '"),
            _line(9, "      'numbers', () {"),
          ]),
        ]),
        <String>['$_kPath:4 ${_message('adds two ')}'],
      );
    });
  });

  group('spec tags', () {
    test('a rename that only drops a spec tag is no deletion', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[_line(3, "  test('loads the deck (A3, D2)', () {")],
            added: <ChangedLine>[_line(3, "  test('loads the deck', () {")],
          ),
        ]),
        isEmpty,
      );
    });

    test('a tag in its own adjacent literal is dropped too', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[
              _line(3, "  test('loads the deck '"),
              _line(4, "      '(A3)', () {"),
            ],
            added: <ChangedLine>[_line(3, "  test('loads the deck', () {")],
          ),
        ]),
        isEmpty,
      );
    });

    test('reads a name that starts on the line after the call', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[_line(3, "  test('loads the deck (A3)', () {")],
            added: <ChangedLine>[
              _line(3, '  test('),
              _line(4, "    'loads the deck',"),
            ],
          ),
        ]),
        isEmpty,
      );
    });

    test('flags a removed name that started on the line after the call', () {
      expect(
        _check(<FileChange>[
          _removed(<ChangedLine>[
            _line(3, '  testWidgets('),
            _line(4, "    'shows the deck',"),
          ]),
        ]),
        <String>['$_kPath:3 ${_message('shows the deck')}'],
      );
    });

    test('a rename that changes more than the tag is still a deletion', () {
      expect(
        _check(<FileChange>[
          _removed(
            <ChangedLine>[_line(3, "  test('loads the deck (A3)', () {")],
            added: <ChangedLine>[_line(3, "  test('loads a deck', () {")],
          ),
        ]),
        <String>['$_kPath:3 ${_message('loads the deck (A3)')}'],
      );
    });
  });
}
