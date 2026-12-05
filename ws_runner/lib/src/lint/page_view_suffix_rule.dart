import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _pages = RegExp(
  r'^(apps|packages)/[^/]+/lib/(.+/)?presentation/pages/.+\.dart$',
);
final RegExp _views = RegExp(
  r'^(apps|packages)/[^/]+/lib/(.+/)?presentation/(.+/)?views/.+\.dart$',
);

/// `smriti/page-view-suffix`: a public widget under `presentation/pages/`
/// ends in `Page`, and one under `presentation/**/views/` in `View`.
class PageViewSuffixRule extends StructureRule {
  @override
  String get id => 'smriti/page-view-suffix';

  @override
  String get guide => namingLintGuide;

  @override
  List<String> get covers => const <String>['smriti/page-view-suffix'];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => _pages.hasMatch(path) || _views.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String suffix = _pages.hasMatch(path) ? 'Page' : 'View';
    return <LintViolation>[
      for (final ClassDeclaration c
          in unit!.declarations.whereType<ClassDeclaration>())
        if (isPublicName(c.namePart.typeName.lexeme) &&
            isWidgetClass(c) &&
            !c.namePart.typeName.lexeme.endsWith(suffix))
          at(
            path,
            unit,
            c,
            'public widget ${c.namePart.typeName.lexeme} in a '
            '${suffix.toLowerCase()}s directory ends in `$suffix`; rename it '
            'or make it private',
          ),
    ];
  }
}
