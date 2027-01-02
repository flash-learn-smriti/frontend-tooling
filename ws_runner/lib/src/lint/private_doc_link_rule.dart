import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

RegExp get _libSource => HostLayout.anyMember(r'lib/.+\.dart$');
final RegExp _privateLink = RegExp(r'\[(?:[A-Za-z]\w*\.)?(_\w+)(?:\.\w+)*\]');

/// `smriti/private-doc-link`: a `///` doc line links a private identifier
/// in brackets, which readers of the API cannot see; state the value in
/// words or drop the brackets.
class PrivateDocLinkRule extends LintRule {
  const PrivateDocLinkRule()
    : super(
        id: 'smriti/private-doc-link',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>['smriti/private-doc-link'],
      );

  @override
  bool appliesTo(String path) => _libSource.hasMatch(path);

  @override
  bool mayReport(String path, String source) =>
      source.contains('[') && source.contains('///');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!mayReport(path, source)) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      if (!line.trimLeft().startsWith('///') || !line.contains('[')) {
        continue;
      }
      final RegExpMatch? link = _privateLink.firstMatch(line);
      if (link != null) {
        out.add(
          violation(
            path,
            i + 1,
            'a doc comment links private ${link.group(1)}, which readers of '
            'the API cannot see; state the value in words or drop the '
            'brackets',
          ),
        );
      }
    }
    return out;
  }
}
