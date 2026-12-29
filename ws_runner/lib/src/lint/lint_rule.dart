import 'package:analyzer/dart/ast/ast.dart';
import 'package:meta/meta.dart';

// quality-ignore: cohesion — LintRule hook defaults stand alone by design

/// Whether a violation fails `ws lint` or is only reported.
enum LintSeverity { error, warning }

/// One broken rule at a line of a root-relative path.
@immutable
class LintViolation {
  const LintViolation({
    required this.rule,
    required this.path,
    required this.line,
    required this.message,
    required this.guide,
    this.severity = LintSeverity.error,
  });

  /// `smriti/<name>`.
  final String rule;
  final String path;
  final int line;
  final String message;

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  final String guide;

  /// Whether the violation fails the run, or is only reported.
  final LintSeverity severity;

  @override
  String toString() => severity == LintSeverity.error
      ? '$path:$line $rule: $message ($guide)'
      : '$path:$line $rule: warning: $message ($guide)';

  @override
  bool operator ==(Object other) =>
      other is LintViolation && '$other' == '$this';

  @override
  int get hashCode => '$this'.hashCode;
}

/// A rule whose [covers] keywords no `docs/lessons` entry may contain.
abstract interface class LessonCovering {
  /// `smriti/<name>`.
  String get id;

  /// Lesson keywords the rule makes redundant.
  List<String> get covers;
}

/// A deterministic check over hand-written Dart, run by `ws lint`.
abstract class LintRule implements LessonCovering {
  const LintRule({
    required this.id,
    required this.guide,
    this.covers = const <String>[],
    this.needsUnit = false,
    this.crossFile = false,
  });

  /// `smriti/<name>`, the id a `// lint-allow:` names.
  @override
  final String id;

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  final String guide;

  /// Lesson keywords the rule makes redundant: no docs/lessons entry may contain one.
  @override
  final List<String> covers;

  /// Whether [check] wants the file's parsed (unresolved) [CompilationUnit].
  final bool needsUnit;

  /// Whether the rule reasons across files: [prepare] then sees every file
  /// it applies to in the workspace, even when only one file is checked.
  final bool crossFile;

  /// Whether the rule checks the root-relative [path]. Generated Dart never
  /// reaches a rule.
  bool appliesTo(String path);

  /// A necessary condition on [path] alone: `false` promises [check] returns
  /// no violation there, whatever [prepare] saw.
  bool reportsOn(String path) => true;

  /// A necessary condition on [path] and [source]: `false` promises [check]
  /// returns no violation there, whatever [prepare] saw.
  bool mayReport(String path, String source) => true;

  /// Awaited before [prepare] by `LintEngine.resolve`, for a [crossFile] rule
  /// that needs the analyzer over the workspace on disk. [targets] are the
  /// root-relative files checked, [sources] every file the run can see.
  Future<void> resolve(
    String root,
    Set<String> targets,
    Map<String, String> sources,
  ) async {}

  /// Called once per run, before [check], with the sources the rule applies
  /// to. A [crossFile] rule indexes them here.
  void prepare(Map<String, String> sources) {}

  /// The violations in one file. [unit] is set when [needsUnit] is.
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]);

  LintViolation violation(
    String path,
    int line,
    String message, {
    LintSeverity severity = LintSeverity.error,
  }) => LintViolation(
    rule: id,
    path: path,
    line: line,
    message: message,
    guide: guide,
    severity: severity,
  );
}
