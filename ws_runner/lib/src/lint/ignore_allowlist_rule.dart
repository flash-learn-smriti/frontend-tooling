import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/source_comments.dart';

RegExp get _dart => HostLayout.anyMember(r'.+\.dart$');

/// The diagnostics hand-written Dart may name in `// ignore:` and
/// `// ignore_for_file:`. Shrink it; grow it only for a diagnostic with no clean code fix.
const Set<String> ignoreAllowlist = <String>{
  'always_specify_types',
  'avoid_annotating_with_dynamic',
  'avoid_catching_errors',
  'avoid_dynamic_calls',
  'avoid_implementing_value_types',
  'avoid_positional_boolean_parameters',
  'avoid_print',
  'avoid_redundant_argument_values',
  'avoid_setters_without_getters',
  'avoid_unused_constructor_parameters',
  'cascade_invocations',
  'close_sinks',
  'deprecated_member_use',
  'discarded_stacks',
  'inference_failure_on_function_invocation',
  'invalid_use_of_visible_for_testing_member',
  'non_constant_identifier_names',
  'one_member_abstracts',
  'only_throw_errors',
  'prefer_constructors_over_static_methods',
  'prefer_final_locals',
  'prefer_function_declarations_over_variables',
  'prefer_initializing_formals',
  'unnecessary_cast',
  'unnecessary_lambdas',
  'use_setters_to_change_properties',
};

/// `smriti/ignore-allowlist`: an `// ignore:` or `// ignore_for_file:` in
/// hand-written Dart names only diagnostics on [ignoreAllowlist], so the
/// analyzer is fixed rather than silenced.
class IgnoreAllowlistRule extends LintRule {
  IgnoreAllowlistRule({this.allowed = ignoreAllowlist})
    : super(
        id: 'smriti/ignore-allowlist',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>[
          'smriti/ignore-allowlist',
          'ignore_for_file',
          'ignore allowlist',
        ],
        needsUnit: true,
      );

  final Set<String> allowed;

  @override
  bool appliesTo(String path) => _dart.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('ignore')) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final SourceComment c in sourceComments(unit!, source))
        for (final String name in ignoredNames(c) ?? const <String>[])
          if (!allowed.contains(name))
            violation(
              path,
              c.line,
              '`$name` is not on the ignore allowlist; fix the code instead '
              'of silencing the analyzer',
            ),
    ];
  }
}
