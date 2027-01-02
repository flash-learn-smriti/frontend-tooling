import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

RegExp get _member => HostLayout.anyMember('');
final RegExp _srcUri = RegExp('^package:([^/]+)/src/');

/// `smriti/test-src-imports`: a test imports another package only through
/// its public libraries, never `package:<other>/src/`.
class TestSrcImportsRule extends TestLintRule {
  const TestSrcImportsRule()
    : super(
        id: 'smriti/test-src-imports',
        covers: const <String>['smriti/test-src-imports'],
      );

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('/src/')) {
      return const <LintViolation>[];
    }
    final String own = _member.firstMatch(path)!.group(1)!.split('/').last;
    return <LintViolation>[
      for (final UriBasedDirective d
          in unit!.directives.whereType<UriBasedDirective>())
        if (_srcUri.firstMatch(d.uri.stringValue ?? '')?.group(1)
            case final String other when other != own)
          at(
            path,
            unit,
            d,
            "imports package:$other/src/; use $other's public library "
            '(narrow it with `show`)',
          ),
    ];
  }
}
