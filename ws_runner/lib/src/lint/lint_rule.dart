import 'package:analyzer/dart/ast/ast.dart';
import 'package:meta/meta.dart';

/// One broken rule at a line of a root-relative path.
@immutable
class LintViolation {
  const LintViolation({
    required this.rule,
    required this.path,
    required this.line,
    required this.message,
    required this.guide,
  });

  /// `smriti/<name>`.
  final String rule;
  final String path;
  final int line;
  final String message;

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  final String guide;

  @override
  String toString() => '$path:$line $rule: $message ($guide)';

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
  /// `smriti/<name>`, the id a `// lint-allow:` names.
  @override
  String get id;

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  String get guide;

  /// Lesson keywords the rule makes redundant: no docs/lessons entry may contain one.
  @override
  List<String> get covers => const <String>[];

  /// Whether [check] wants the file's parsed (unresolved) [CompilationUnit].
  bool get needsUnit => false;

  /// Whether the rule reasons across files: [prepare] then sees every file
  /// it applies to in the workspace, even when only one file is checked.
  bool get crossFile => false;

  /// Whether the rule checks the root-relative [path]. Generated Dart never
  /// reaches a rule.
  bool appliesTo(String path);

  /// A necessary condition on [path] alone: `false` promises [check] returns
  /// no violation there, whatever [prepare] saw.
  bool reportsOn(String path) => true;

  /// A necessary condition on [path] and [source]: `false` promises [check]
  /// returns no violation there, whatever [prepare] saw.
  bool mayReport(String path, String source) => true;

  /// Called once per run, before [check], with the sources the rule applies
  /// to. A [crossFile] rule indexes them here.
  void prepare(Map<String, String> sources) {}

  /// The violations in one file. [unit] is set when [needsUnit] is.
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]);

  LintViolation violation(String path, int line, String message) =>
      LintViolation(
        rule: id,
        path: path,
        line: line,
        message: message,
        guide: guide,
      );
}
