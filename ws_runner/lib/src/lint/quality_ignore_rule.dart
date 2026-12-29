import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/quality/quality_ignore.dart';

/// `smriti/quality-ignore`: a `// quality-ignore: <rule-id> — <reason>`
/// directive names a known `ws quality` rule, gives a reason of at least three
/// words that says why the file is right as it is, and is written once per
/// rule on its own line.
class QualityIgnoreRule extends LintRule {
  const QualityIgnoreRule()
    : super(
        id: 'smriti/quality-ignore',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>['smriti/quality-ignore', 'quality-ignore'],
        needsUnit: true,
      );

  @override
  bool appliesTo(String path) => path.endsWith('.dart');

  @override
  bool mayReport(String path, String source) =>
      source.contains('quality-ignore');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final QualityIgnoreIssue issue in parseQualityIgnores(
      unit!,
      source,
    ).issues)
      violation(path, issue.line, issue.message),
  ];
}
