import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/arb_source.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// `smriti/arb-descriptions`: Every message key of an `en` ARB has an `@key` entry with a non-empty
/// `description`.
///
/// ponytail: an unparseable ARB is skipped here; `smriti/arb-parity` reports it.
class ArbDescriptionsRule extends LintRule {
  @override
  String get id => 'smriti/arb-descriptions';

  @override
  String get guide => 'docs/guides/localization.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/arb-descriptions',
    'ARB description',
  ];

  @override
  bool appliesTo(String path) => path.endsWith('_en.arb');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final ArbSource? arb = ArbSource.parse(source);
    if (arb == null) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final String key in arb.keys)
        if (!_hasDescription(arb.json['@$key']))
          LintViolation(
            rule: id,
            path: path,
            line: arb.lineOf(key),
            message: '"$key" has no @$key description',
            guide: guide,
          ),
    ];
  }

  bool _hasDescription(Object? meta) {
    if (meta is! Map<String, Object?>) {
      return false;
    }
    final Object? description = meta['description'];
    return description is String && description.trim().isNotEmpty;
  }
}
