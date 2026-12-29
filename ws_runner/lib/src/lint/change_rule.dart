import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// A deterministic check over a change compared with its base.
abstract class ChangeRule implements LessonCovering {
  const ChangeRule({
    required this.id,
    required this.guide,
    this.covers = const <String>[],
  });

  /// `smriti/<name>`.
  @override
  final String id;

  /// Lesson keywords the rule makes redundant: no docs/lessons entry may contain one.
  @override
  final List<String> covers;

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  final String guide;

  List<LintViolation> check(ChangeSet change);

  LintViolation violation(String path, int line, String message) =>
      LintViolation(
        rule: id,
        path: path,
        line: line,
        message: message,
        guide: guide,
      );
}
