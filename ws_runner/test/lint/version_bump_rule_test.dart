import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kMessage =
    'lib/ changed without a version bump in this pubspec.yaml '
    '(patch for a fix, minor for a feature, major for a breaking change)';
const String _kGuide = 'docs/guides/code_style.md#Versioning';
const String _kBasePubspec = 'name: a\nversion: 1.0.0\n';

FileChange _lib(String path) => FileChange(
  path: path,
  added: const <ChangedLine>[ChangedLine(line: 1, text: 'x', hunk: 0)],
);

FileChange _bump({String path = 'packages/a/pubspec.yaml', String? text}) =>
    FileChange(
      path: path,
      baseSource: _kBasePubspec,
      removed: const <ChangedLine>[
        ChangedLine(line: 2, text: 'version: 1.0.0', hunk: 0),
      ],
      added: <ChangedLine>[
        ChangedLine(line: 2, text: text ?? 'version: 1.0.1', hunk: 0),
      ],
    );

List<LintViolation> _check(List<FileChange> files, {StepAllowances? step}) =>
    const VersionBumpRule().check(
      ChangeSet(base: 'origin/dev', files: files, step: step),
    );

List<String> _paths(List<LintViolation> v) =>
    v.map((LintViolation x) => '${x.path}:${x.line}').toList();

void main() {
  group('VersionBumpRule', () {
    test('has its id and guide', () {
      const VersionBumpRule rule = VersionBumpRule();
      expect(rule.id, 'smriti/version-bump');
      expect(rule.guide, _kGuide);
    });

    test(
      'flags a changed lib file without a pubspec bump, with exact text',
      () {
        final List<LintViolation> v = _check(<FileChange>[
          _lib('packages/a/lib/src/x.dart'),
        ]);
        expect(v, hasLength(1));
        expect(v.single.rule, 'smriti/version-bump');
        expect(v.single.path, 'packages/a/pubspec.yaml');
        expect(v.single.line, 1);
        expect(v.single.message, _kMessage);
        expect(v.single.guide, _kGuide);
      },
    );

    test('passes when the pubspec gains a version line', () {
      expect(
        _check(<FileChange>[_lib('packages/a/lib/a.dart'), _bump()]),
        isEmpty,
      );
    });

    test('accepts version with extra spacing and a build suffix', () {
      expect(
        _check(<FileChange>[
          _lib('packages/a/lib/a.dart'),
          _bump(text: 'version:   2.0.0+3'),
        ]),
        isEmpty,
      );
    });

    test('an added non-version pubspec line is not a bump', () {
      const FileChange other = FileChange(
        path: 'packages/a/pubspec.yaml',
        baseSource: _kBasePubspec,
        added: <ChangedLine>[
          ChangedLine(line: 5, text: '  meta: ^1.0.0', hunk: 0),
        ],
      );
      expect(
        _check(<FileChange>[_lib('packages/a/lib/a.dart'), other]),
        hasLength(1),
      );
    });

    test('a removed version line alone is not a bump', () {
      const FileChange removedOnly = FileChange(
        path: 'packages/a/pubspec.yaml',
        baseSource: _kBasePubspec,
        removed: <ChangedLine>[
          ChangedLine(line: 2, text: 'version: 1.0.0', hunk: 0),
        ],
      );
      expect(
        _check(<FileChange>[_lib('packages/a/lib/a.dart'), removedOnly]),
        hasLength(1),
      );
    });

    test('a version: with no value is not a bump', () {
      expect(
        _check(<FileChange>[
          _lib('packages/a/lib/a.dart'),
          _bump(text: 'version:'),
        ]),
        hasLength(1),
      );
    });

    test('an indented version line is not a bump', () {
      expect(
        _check(<FileChange>[
          _lib('packages/a/lib/a.dart'),
          _bump(text: '  version: 1.2.3'),
        ]),
        hasLength(1),
      );
    });

    test('skips every member when running under a step', () {
      expect(
        _check(<FileChange>[
          _lib('packages/a/lib/a.dart'),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('covers created, deleted, renamed and removed-line changes', () {
      final List<FileChange> changes = <FileChange>[
        const FileChange(path: 'packages/a/lib/created.dart', created: true),
        const FileChange(
          path: 'packages/b/lib/deleted.dart',
          deleted: true,
          baseSource: 'class B {}',
        ),
        const FileChange(
          path: 'packages/c/lib/new_name.dart',
          oldPath: 'packages/c/lib/old_name.dart',
        ),
        const FileChange(
          path: 'packages/d/lib/removed.dart',
          baseSource: 'x',
          removed: <ChangedLine>[ChangedLine(line: 1, text: 'x', hunk: 0)],
        ),
      ];
      expect(_paths(_check(changes)), <String>[
        'packages/a/pubspec.yaml:1',
        'packages/b/pubspec.yaml:1',
        'packages/c/pubspec.yaml:1',
        'packages/d/pubspec.yaml:1',
      ]);
    });

    test('counts a file renamed into lib from elsewhere', () {
      expect(
        _paths(
          _check(<FileChange>[
            const FileChange(
              path: 'packages/a/lib/moved.dart',
              oldPath: 'packages/a/test/moved.dart',
            ),
          ]),
        ),
        <String>['packages/a/pubspec.yaml:1'],
      );
    });

    test('counts generated dart under lib', () {
      expect(
        _paths(_check(<FileChange>[_lib('packages/a/lib/src/model.g.dart')])),
        <String>['packages/a/pubspec.yaml:1'],
      );
      expect(
        _check(<FileChange>[_lib('packages/a/lib/src/model.freezed.dart')]),
        hasLength(1),
      );
    });

    test('ignores changes outside lib/', () {
      expect(
        _check(<FileChange>[
          _lib('packages/a/test/a_test.dart'),
          _lib('packages/a/README.md'),
          _lib('packages/a/bin/a.dart'),
          _lib('packages/a/library/a.dart'),
        ]),
        isEmpty,
      );
    });

    test('skips a member whose pubspec never had a version', () {
      const FileChange pubspec = FileChange(
        path: 'apps/app/pubspec.yaml',
        baseSource: 'name: app\npublish_to: none\n',
        added: <ChangedLine>[
          ChangedLine(line: 3, text: 'dependencies:', hunk: 0),
        ],
      );
      expect(
        _check(<FileChange>[_lib('apps/app/lib/main.dart'), pubspec]),
        isEmpty,
      );
    });

    test('a pubspec that adds its first version is a bump', () {
      const FileChange pubspec = FileChange(
        path: 'tool/t/pubspec.yaml',
        baseSource: 'name: t\n',
        added: <ChangedLine>[
          ChangedLine(line: 2, text: 'version: 0.1.0', hunk: 0),
        ],
      );
      expect(_check(<FileChange>[_lib('tool/t/lib/t.dart'), pubspec]), isEmpty);
    });

    test('handles apps, packages and tool members independently', () {
      final List<LintViolation> v = _check(<FileChange>[
        _lib('apps/smriti/lib/main.dart'),
        _lib('packages/a/lib/a.dart'),
        _lib('packages/b/lib/b.dart'),
        _lib('tool/ws_runner/lib/w.dart'),
        _bump(path: 'packages/b/pubspec.yaml'),
      ]);
      expect(_paths(v), <String>[
        'apps/smriti/pubspec.yaml:1',
        'packages/a/pubspec.yaml:1',
        'tool/ws_runner/pubspec.yaml:1',
      ]);
    });

    test('reports one violation per member however many files changed', () {
      expect(
        _check(<FileChange>[
          _lib('packages/a/lib/a.dart'),
          _lib('packages/a/lib/b.dart'),
          _lib('packages/a/lib/src/c.dart'),
        ]),
        hasLength(1),
      );
    });

    test('a bump in one member does not cover another', () {
      expect(
        _paths(
          _check(<FileChange>[
            _lib('packages/a/lib/a.dart'),
            _lib('packages/b/lib/b.dart'),
            _bump(),
          ]),
        ),
        <String>['packages/b/pubspec.yaml:1'],
      );
    });

    test('passes an empty change', () {
      expect(_check(const <FileChange>[]), isEmpty);
    });
  });
}
