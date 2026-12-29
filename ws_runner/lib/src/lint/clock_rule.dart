import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _rawNow = RegExp(r'DateTime\.(now|timestamp)\b');
final RegExp _appLib = RegExp(r'^(apps|packages)/[^/]+/lib/.+\.dart$');

/// `smriti/clock`: no non-comment line in `apps/*/lib` or `packages/*/lib`
/// reads the raw wall clock. Text-level.
class ClockRule extends LintRule {
  const ClockRule()
    : super(
        id: 'smriti/clock',
        guide: 'docs/guides/dependency_injection.md#Adding a dependency',
        covers: const <String>[
          'smriti/clock',
          'DateTime.now()',
          'DateTime.timestamp',
        ],
      );

  @override
  bool appliesTo(String path) => _appLib.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('DateTime.')) {
      return const <LintViolation>[];
    }
    final List<String> lines = source.split('\n');
    return <LintViolation>[
      for (int i = 0; i < lines.length; i++)
        if (!lines[i].trimLeft().startsWith('//') && _rawNow.hasMatch(lines[i]))
          violation(
            path,
            i + 1,
            'raw DateTime.now()/DateTime.timestamp(); use an injected Clock',
          ),
    ];
  }
}
