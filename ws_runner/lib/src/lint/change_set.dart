import 'package:meta/meta.dart';

/// One added or removed line of a unified diff.
@immutable
class ChangedLine {
  const ChangedLine({
    required this.line,
    required this.text,
    required this.hunk,
  });

  /// 1-based: in the base file for a removed line, in the head file for an
  /// added one.
  final int line;

  /// The line without its leading `+` or `-`.
  final String text;

  /// 0-based index of the `@@` hunk within the file.
  final int hunk;
}

/// What one file did between the base and the head.
@immutable
class FileChange {
  const FileChange({
    required this.path,
    this.oldPath,
    this.removed = const <ChangedLine>[],
    this.added = const <ChangedLine>[],
    this.deleted = false,
    this.created = false,
    this.binary = false,
    this.baseSource,
    this.headSource,
  });

  /// The head path; for a deleted file, its base path.
  final String path;

  /// The base path of a renamed file.
  final String? oldPath;
  final List<ChangedLine> removed;
  final List<ChangedLine> added;
  final bool deleted;
  final bool created;

  /// Git reports it as binary: no lines, and no [baseSource].
  final bool binary;

  /// The whole file at the base; `null` for a created file.
  final String? baseSource;

  /// The current source when needed to validate added directives.
  final String? headSource;
}

/// What a plan step's `removes:` frontmatter allows to disappear.
@immutable
class StepAllowances {
  const StepAllowances({
    this.tests = const <String>[],
    this.ponytails = const <String>[],
    this.files = const <String>[],
    this.removesFiles = const <String>[],
    this.testFiles = const <String>[],
    this.goldens = const <String>[],
    this.doDeletes = const <String>[],
    this.dontPaths = const <String>[],
    this.chainTests = const <String, List<String>>{},
    this.innerTests = const <String, String>{},
    this.refactor = false,
  });

  /// Whether the step's frontmatter sets `tdd: refactor`.
  final bool refactor;

  /// Exact test or group names the step deletes on purpose.
  final List<String> tests;

  /// Substrings of the `ponytail:` text the step removes on purpose.
  final List<String> ponytails;

  /// The frontmatter `files:` list.
  final List<String> files;

  /// Files listed under `removes.files`; deleting one accepts all its tests.
  final List<String> removesFiles;

  /// The `file:` of each frontmatter `tests:` entry.
  final List<String> testFiles;

  /// The frontmatter `goldens:` list; empty when it is not a list.
  final List<String> goldens;

  /// Backticked paths in the `Do` bullets that delete, remove or drop.
  final List<String> doDeletes;

  /// Backticked paths in the `Don't` section.
  final List<String> dontPaths;

  /// Case names that earlier steps of the same chain listed in `tests:`,
  /// by test file; such a file may be edited while those cases stay intact.
  final Map<String, List<String>> chainTests;

  /// The reason each `tests:` entry with an `inner:` key gives, by its `file:`;
  /// such a test may import its own package's `src/`.
  final Map<String, String> innerTests;
}

/// A change against [base], as the change rules see it.
@immutable
class ChangeSet {
  const ChangeSet({required this.base, required this.files, this.step});

  final String base;
  final List<FileChange> files;

  /// Non-null only when running under agentctl with a step file.
  final StepAllowances? step;
}
