import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/file-length`: a hand-written file under an app's or a package's
/// `lib/` is at most [maxLines] lines; past that it splits into `part` files.
/// Reported at the first declaration, where a `lint-allow` can sit.
class FileLengthRule extends LintRule {
  FileLengthRule({this.maxLines = 400});

  final int maxLines;

  @override
  String get id => 'smriti/file-length';

  @override
  String get guide => layoutLintGuide;

  @override
  List<String> get covers => const <String>['smriti/file-length', '400 lines'];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final int lines = lineCount(source);
    if (lines <= maxLines) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      violation(
        path,
        unit!.declarations.isEmpty ? 1 : lineOf(unit, unit.declarations.first),
        '$lines lines; split it into `part` files of at most $maxLines',
      ),
    ];
  }
}
