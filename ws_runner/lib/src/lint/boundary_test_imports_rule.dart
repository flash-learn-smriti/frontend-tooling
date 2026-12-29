import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _boundary = RegExp(
  r'^(apps|packages)/[^/]+/test/boundary/.+\.dart$',
);
final RegExp _member = RegExp('^((?:apps|packages)/([^/]+))/');

/// `smriti/boundary-test-imports`: a file under a member's `test/boundary/`
/// reaches its own package only through `package:<own>/<own>.dart`,
/// `package:<own>/di/` and `package:<own>/l10n/`, and a relative import
/// stays inside `test/boundary/`.
class BoundaryTestImportsRule extends TestLintRule {
  const BoundaryTestImportsRule()
    : super(
        id: 'smriti/boundary-test-imports',
        covers: const <String>['smriti/boundary-test-imports'],
      );

  @override
  bool appliesTo(String path) => _boundary.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('/src/') && !source.contains('../')) {
      return const <LintViolation>[];
    }
    final RegExpMatch member = _member.firstMatch(path)!;
    final String own = member.group(2)!;
    final String boundary = '${member.group(1)}/test/boundary/';
    final List<LintViolation> out = <LintViolation>[];
    for (final UriBasedDirective d
        in unit!.directives.whereType<UriBasedDirective>()) {
      final String uri = d.uri.stringValue ?? '';
      if (uri.startsWith('package:$own/') && uri.contains('/src/')) {
        out.add(
          at(
            path,
            unit,
            d,
            'imports package:$own/src/…; a boundary test reaches $own only '
            'through its public libraries',
          ),
        );
      } else if (uri.startsWith('.') &&
          !p.posix
              .normalize(p.posix.join(p.posix.dirname(path), uri))
              .startsWith(boundary)) {
        out.add(
          at(
            path,
            unit,
            d,
            'relative import leaves test/boundary/; move the helper under '
            'test/boundary/',
          ),
        );
      }
    }
    return out;
  }
}
