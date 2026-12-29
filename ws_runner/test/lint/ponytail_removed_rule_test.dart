import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kMessage =
    'a ponytail: limitation was removed but the code it marks stays; keep it, '
    "remove the code, or list it under the step's removes.ponytails";
const String _kPath = 'packages/a/lib/a.dart';

ChangedLine _line(int line, String text, {int hunk = 0}) =>
    ChangedLine(line: line, text: text, hunk: hunk);

List<String> _check(ChangeSet change) => <String>[
  for (final LintViolation v in const PonytailRemovedRule().check(change))
    '${v.path}:${v.line} ${v.message}',
];

ChangeSet _set(List<FileChange> files, {StepAllowances? step}) =>
    ChangeSet(base: 'origin/dev', files: files, step: step);

void main() {
  const PonytailRemovedRule rule = PonytailRemovedRule();

  test('has the documented id and guide', () {
    expect(rule.id, 'smriti/ponytail-removed');
    expect(rule.guide, 'docs/guides/code_style.md#Comments');
  });

  group('flags a removed ponytail whose code stays', () {
    test('reports the base line with the exact message', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: slow\nfinal int a = 1;\nfinal int b = 2;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: slow')],
        ),
      ]);
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });

    test('reports each removed ponytail line separately', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource:
              '// ponytail: one\nfinal int a = 1;\n'
              '// ponytail: two\nfinal int b = 2;\n',
          removed: <ChangedLine>[
            _line(1, '// ponytail: one'),
            _line(3, '// ponytail: two', hunk: 1),
          ],
        ),
      ]);
      expect(_check(change), <String>[
        '$_kPath:1 $_kMessage',
        '$_kPath:3 $_kMessage',
      ]);
    });

    test('ignores removed lines without ponytail:', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: 'final int a = 1;\n',
          removed: <ChangedLine>[_line(1, 'final int a = 1;')],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('ignores non-dart files', () {
      final ChangeSet change = _set(<FileChange>[
        const FileChange(
          path: 'packages/a/README.md',
          baseSource: 'ponytail: x\n',
          removed: <ChangedLine>[
            ChangedLine(line: 1, text: 'ponytail: x', hunk: 0),
          ],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('ignores added ponytail lines', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          created: true,
          added: <ChangedLine>[_line(1, '// ponytail: new')],
        ),
      ]);
      expect(_check(change), isEmpty);
    });
  });

  group('allows a removed ponytail', () {
    test('when the file was deleted', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          deleted: true,
          baseSource: '// ponytail: x\nfinal int a = 1;\n',
          removed: <ChangedLine>[
            _line(1, '// ponytail: x'),
            _line(2, 'final int a = 1;'),
          ],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('when the code right below it was removed too', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: 'final int z = 0;\n// ponytail: x\nfinal int a = 1;\n',
          removed: <ChangedLine>[
            _line(2, '// ponytail: x'),
            _line(3, 'final int a = 1;'),
          ],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('when the code is below further comment and blank lines', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource:
              '// ponytail: x\n// more detail\n\n// and more\nfinal int a = 1;\n'
              'final int b = 2;\n',
          removed: <ChangedLine>[
            _line(1, '// ponytail: x'),
            _line(2, '// more detail'),
            _line(3, ''),
            _line(4, '// and more'),
            _line(5, 'final int a = 1;'),
          ],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('is flagged when only the comment lines below it were removed', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: x\n// more\nfinal int a = 1;\n',
          removed: <ChangedLine>[
            _line(1, '// ponytail: x'),
            _line(2, '// more'),
          ],
        ),
      ]);
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });

    test('when it is reworded in the same hunk of the same file', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: old\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: old')],
          added: <ChangedLine>[_line(1, '// ponytail: new')],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('is flagged when the added ponytail is in a different hunk', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: old\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: old')],
          added: <ChangedLine>[_line(9, '// ponytail: new', hunk: 1)],
        ),
      ]);
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });

    test('when the identical trimmed text is added in another file', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '    // ponytail: moved\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '    // ponytail: moved')],
        ),
        FileChange(
          path: 'packages/a/lib/b.dart',
          created: true,
          added: <ChangedLine>[_line(4, '  // ponytail: moved')],
        ),
      ]);
      expect(_check(change), isEmpty);
    });

    test('is flagged when a different ponytail is added elsewhere', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: moved\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: moved')],
        ),
        FileChange(
          path: 'packages/a/lib/b.dart',
          created: true,
          added: <ChangedLine>[_line(4, '// ponytail: other')],
        ),
      ]);
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });

    test('when a step allowance is a substring of the removed line', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: linear scan is slow\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: linear scan is slow')],
        ),
      ], step: const StepAllowances(ponytails: <String>['linear scan']));
      expect(_check(change), isEmpty);
    });

    test('is flagged when no step allowance matches the removed line', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: linear scan is slow\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: linear scan is slow')],
        ),
      ], step: const StepAllowances(ponytails: <String>['binary search']));
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });
  });

  group('edge cases', () {
    test('is flagged when the base source is not known', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          removed: <ChangedLine>[_line(1, '// ponytail: x')],
        ),
      ]);
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });

    test('is flagged when only comment and blank lines follow to the end', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: x\n// more\n',
          removed: <ChangedLine>[
            _line(1, '// ponytail: x'),
            _line(2, '// more'),
          ],
        ),
      ]);
      expect(_check(change), <String>['$_kPath:1 $_kMessage']);
    });

    test('reports across files in change order', () {
      final ChangeSet change = _set(<FileChange>[
        FileChange(
          path: _kPath,
          baseSource: '// ponytail: a\nfinal int a = 1;\n',
          removed: <ChangedLine>[_line(1, '// ponytail: a')],
        ),
        FileChange(
          path: 'packages/a/lib/b.dart',
          baseSource: 'final int z = 0;\n// ponytail: b\nfinal int q = 1;\n',
          removed: <ChangedLine>[_line(2, '// ponytail: b')],
        ),
      ]);
      expect(_check(change), <String>[
        '$_kPath:1 $_kMessage',
        'packages/a/lib/b.dart:2 $_kMessage',
      ]);
    });
  });
}
