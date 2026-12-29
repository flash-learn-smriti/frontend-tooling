import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _member = RegExp('^(?:apps|packages)/([^/]+)/');
final RegExp _memberDart = RegExp(
  r'^(?:apps|packages)/[^/]+/(?:lib|test|integration_test)/.+\.dart$',
);

/// `smriti/narrow-entry`: no import or export of a configured wide barrel
/// (`narrow_entry.barrels` of `tooling.yaml`) from an app's or a package's
/// `lib`, `test` or `integration_test`. A package may import its own barrel;
/// the import of a concern library it re-exports is the narrow path.
class NarrowEntryRule extends AstLintRule {
  NarrowEntryRule({required this._barrels})
    : super(
        id: 'smriti/narrow-entry',
        guide: 'docs/guides/code_style.md#Custom lint rules',
        covers: const <String>['smriti/narrow-entry'],
      );

  final List<String> _barrels;

  @override
  bool appliesTo(String path) =>
      _memberDart.hasMatch(path) && !isGeneratedDart(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (_barrels.isEmpty) {
      return const <LintViolation>[];
    }
    final String? own = _member.firstMatch(path)?.group(1);
    final List<LintViolation> out = <LintViolation>[];
    for (final NamespaceDirective d
        in unit!.directives.whereType<NamespaceDirective>()) {
      final String uri = d.uri.stringValue ?? '';
      if (!_barrels.contains(uri) || uri.startsWith('package:$own/')) {
        continue;
      }
      out.add(
        at(
          path,
          unit,
          d,
          'imports $uri, a wide barrel; import the concern library it '
          're-exports instead',
        ),
      );
    }
    return out;
  }
}
