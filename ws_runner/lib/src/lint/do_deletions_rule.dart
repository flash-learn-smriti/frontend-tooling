import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// `smriti/do-deletions`: a path the step's `Do` list deletes must be
/// deleted, or renamed away, by the change.
class DoDeletionsRule extends ChangeRule {
  const DoDeletionsRule()
    : super(
        id: 'smriti/do-deletions',
        guide: 'docs/guides/planning.md#Step files',
        covers: const <String>[
          'smriti/do-deletions',
          'path the Do list deletes',
        ],
      );

  @override
  List<LintViolation> check(ChangeSet change) {
    final StepAllowances? step = change.step;
    if (step == null) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final String path in step.doDeletes)
        if (!_isDeleted(change.files, path))
          violation(
            path,
            1,
            "the step's Do list deletes `$path`, but the change doesn't "
            'delete it',
          ),
    ];
  }

  static bool _isDeleted(List<FileChange> files, String path) {
    if (path.endsWith('/')) {
      return files.any(
            (FileChange f) => f.deleted && f.path.startsWith(path),
          ) &&
          !files.any((FileChange f) => !f.deleted && f.path.startsWith(path));
    }
    return files.any(
      (FileChange f) => (f.path == path && f.deleted) || f.oldPath == path,
    );
  }
}
