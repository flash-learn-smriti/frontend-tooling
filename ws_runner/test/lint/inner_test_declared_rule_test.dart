import 'package:test/test.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/inner_test_declared_rule.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

const String kPath = 'packages/feature_x/test/data/x_repository_test.dart';

const String kMessage =
    'imports package:feature_x/src/ but the step does not declare '
    '$kPath inner: give its tests: entry an inner: reason, or test through '
    'the barrel under test/boundary/';

ChangedLine _line(int line, String text, [int hunk = 0]) =>
    ChangedLine(line: line, text: text, hunk: hunk);

List<LintViolation> _run(List<FileChange> files, {StepAllowances? step}) =>
    const InnerTestDeclaredRule().check(
      ChangeSet(base: 'origin/dev', files: files, step: step),
    );

void main() {
  group('InnerTestDeclaredRule', () {
    test('reports nothing without a step', () {
      expect(
        _run(<FileChange>[
          FileChange(
            path: kPath,
            created: true,
            added: <ChangedLine>[
              _line(1, "import 'package:feature_x/src/data/x.dart';"),
            ],
          ),
        ]),
        isEmpty,
      );
    });

    test('flags a created test importing its own src without inner', () {
      final List<LintViolation> v = _run(<FileChange>[
        FileChange(
          path: kPath,
          created: true,
          added: <ChangedLine>[
            _line(1, "import 'package:feature_x/src/data/x.dart';"),
          ],
        ),
      ], step: const StepAllowances());
      expect(v, hasLength(1));
      expect(v.single.path, kPath);
      expect(v.single.line, 1);
      expect(v.single.message, kMessage);
    });

    test('flags a src import added to an existing test', () {
      final List<LintViolation> v = _run(<FileChange>[
        FileChange(
          path: kPath,
          added: <ChangedLine>[
            _line(7, "import 'package:feature_x/src/data/x.dart';"),
          ],
        ),
      ], step: const StepAllowances());
      expect(v, hasLength(1));
      expect(v.single.path, kPath);
      expect(v.single.line, 7);
      expect(v.single.message, kMessage);
    });

    test('passes a declared inner test', () {
      expect(
        _run(
          <FileChange>[
            FileChange(
              path: kPath,
              created: true,
              added: <ChangedLine>[
                _line(1, "import 'package:feature_x/src/data/x.dart';"),
              ],
            ),
          ],
          step: const StepAllowances(
            innerTests: <String, String>{kPath: 'reason'},
          ),
        ),
        isEmpty,
      );
    });

    test('ignores boundary tests', () {
      expect(
        _run(<FileChange>[
          FileChange(
            path: 'packages/feature_x/test/boundary/x_test.dart',
            created: true,
            added: <ChangedLine>[
              _line(1, "import 'package:feature_x/src/data/x.dart';"),
            ],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('ignores imports of other packages src and of the barrel', () {
      expect(
        _run(<FileChange>[
          FileChange(
            path: kPath,
            created: true,
            added: <ChangedLine>[
              _line(1, "import 'package:core/src/a.dart';"),
              _line(2, "import 'package:feature_x/feature_x.dart';"),
            ],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('reports a file once', () {
      final List<LintViolation> v = _run(<FileChange>[
        FileChange(
          path: kPath,
          created: true,
          added: <ChangedLine>[
            _line(1, "import 'package:feature_x/src/data/x.dart';"),
            _line(2, "import 'package:feature_x/src/data/y.dart';"),
          ],
        ),
      ], step: const StepAllowances());
      expect(v, hasLength(1));
      expect(v.single.path, kPath);
      expect(v.single.line, 1);
      expect(v.single.message, kMessage);
    });

    test('ignores deleted files and lib files', () {
      expect(
        _run(<FileChange>[
          FileChange(
            path: kPath,
            deleted: true,
            removed: <ChangedLine>[
              _line(1, "import 'package:feature_x/src/data/x.dart';"),
            ],
          ),
          FileChange(
            path: 'packages/feature_x/lib/src/a.dart',
            added: <ChangedLine>[
              _line(1, "import 'package:feature_x/src/data/x.dart';"),
            ],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('handles double quotes and apps', () {
      final List<LintViolation> v = _run(<FileChange>[
        FileChange(
          path: 'apps/smriti/test/a_test.dart',
          created: true,
          added: <ChangedLine>[_line(1, 'import "package:smriti/src/a.dart";')],
        ),
      ], step: const StepAllowances());
      expect(v, hasLength(1));
      expect(v.single.path, 'apps/smriti/test/a_test.dart');
      expect(v.single.line, 1);
      expect(
        v.single.message,
        contains('imports package:smriti/src/ but the step does not declare '),
      );
      expect(v.single.message, contains('smriti'));
    });
  });
}
