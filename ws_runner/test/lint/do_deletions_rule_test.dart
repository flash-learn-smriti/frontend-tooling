import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String kFile = 'packages/foo/lib/old.dart';
const String kDir = 'packages/foo/lib/legacy/';

String _message(String path) =>
    "the step's Do list deletes `$path`, but the change doesn't delete it";

List<LintViolation> _run(List<FileChange> files, {StepAllowances? step}) =>
    const DoDeletionsRule().check(
      ChangeSet(base: 'origin/dev', files: files, step: step),
    );

List<String> _check(List<FileChange> files, {StepAllowances? step}) => <String>[
  for (final LintViolation v in _run(files, step: step))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  group('DoDeletionsRule identity', () {
    test('has the rule id and guide', () {
      const DoDeletionsRule rule = DoDeletionsRule();
      expect(rule.id, 'smriti/do-deletions');
      expect(rule.guide, 'docs/guides/planning.md#Step files');
    });

    test('covers the deleted-path phrase', () {
      expect(
        const DoDeletionsRule().covers,
        equals(<String>['smriti/do-deletions', 'path the Do list deletes']),
      );
    });

    test('appears in the default change rules', () {
      expect(
        defaultChangeRules().map((ChangeRule r) => r.id),
        contains('smriti/do-deletions'),
      );
    });
  });

  group('DoDeletionsRule flags', () {
    test('a listed file the change leaves in place', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: kFile),
        ], step: const StepAllowances(doDeletes: <String>[kFile])),
        <String>['$kFile:1 ${_message(kFile)}'],
      );
    });

    test('a listed file the change does not touch at all', () {
      expect(
        _check(
          <FileChange>[],
          step: const StepAllowances(doDeletes: <String>[kFile]),
        ),
        <String>['$kFile:1 ${_message(kFile)}'],
      );
    });

    test('a listed directory with no deleted file under it', () {
      expect(
        _check(
          <FileChange>[],
          step: const StepAllowances(doDeletes: <String>[kDir]),
        ),
        <String>['$kDir:1 ${_message(kDir)}'],
      );
    });

    test('a listed directory that still has a non-deleted change under it', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: '${kDir}a.dart', deleted: true),
          const FileChange(path: '${kDir}b.dart'),
        ], step: const StepAllowances(doDeletes: <String>[kDir])),
        <String>['$kDir:1 ${_message(kDir)}'],
      );
    });

    test('each unmet path separately', () {
      expect(
        _check(
          <FileChange>[const FileChange(path: kFile, deleted: true)],
          step: const StepAllowances(
            doDeletes: <String>['packages/foo/lib/a.dart', kFile, kDir],
          ),
        ),
        <String>[
          'packages/foo/lib/a.dart:1 ${_message('packages/foo/lib/a.dart')}',
          '$kDir:1 ${_message(kDir)}',
        ],
      );
    });
  });

  group('DoDeletionsRule passes', () {
    test('without a step', () {
      expect(_check(<FileChange>[]), isEmpty);
    });

    test('a step with no Do deletions', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: kFile),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('a listed file the change deletes', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: kFile, deleted: true),
        ], step: const StepAllowances(doDeletes: <String>[kFile])),
        isEmpty,
      );
    });

    test('a listed file the change renames away', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: 'packages/foo/lib/new.dart', oldPath: kFile),
        ], step: const StepAllowances(doDeletes: <String>[kFile])),
        isEmpty,
      );
    });

    test('a listed directory whose files are all deleted', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: '${kDir}a.dart', deleted: true),
          const FileChange(path: '${kDir}sub/b.dart', deleted: true),
        ], step: const StepAllowances(doDeletes: <String>[kDir])),
        isEmpty,
      );
    });

    test('a listed directory when other directories change', () {
      expect(
        _check(<FileChange>[
          const FileChange(path: '${kDir}a.dart', deleted: true),
          const FileChange(path: 'packages/foo/lib/other/b.dart'),
        ], step: const StepAllowances(doDeletes: <String>[kDir])),
        isEmpty,
      );
    });
  });

  group('DoDeletionsRule violation shape', () {
    test('carries the rule id, guide, path and line 1', () {
      final List<LintViolation> v = _run(
        <FileChange>[],
        step: const StepAllowances(doDeletes: <String>[kFile]),
      );
      expect(v, hasLength(1));
      expect(v.single.rule, 'smriti/do-deletions');
      expect(v.single.guide, 'docs/guides/planning.md#Step files');
      expect(v.single.path, kFile);
      expect(v.single.line, 1);
    });
  });
}
