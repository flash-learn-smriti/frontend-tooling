import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// A deterministic check over a change compared with its base.
abstract class ChangeRule implements LessonCovering {
  /// `smriti/<name>`.
  @override
  String get id;

  @override
  List<String> get covers => const <String>[];

  /// The guide section the rule enforces: `docs/guides/<file>.md#<Heading>`.
  String get guide;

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
