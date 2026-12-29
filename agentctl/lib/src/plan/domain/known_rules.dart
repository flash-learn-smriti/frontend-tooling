import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:ws_runner/ws_runner.dart'
    show ChangeRule, LintRule, defaultChangeRules, defaultLintRules;
import 'package:yaml/yaml.dart';

// quality-ignore: computational-isolation — loadYaml only parses the analysis_options text the caller has already read.

Set<String> get customLintIds => <String>{
  for (final LintRule r in defaultLintRules()) r.id,
  for (final ChangeRule r in defaultChangeRules()) r.id,
};

const Set<String> analyzerCoreIds = <String>{
  'avoid_unused_constructor_parameters',
  'unused_import',
  'unused_local_variable',
  'unused_element',
  'unused_field',
  'unused_shown_name',
  'dead_code',
  'deprecated_member_use',
  'deprecated_member_use_from_same_package',
  'invalid_use_of_protected_member',
  'invalid_use_of_visible_for_testing_member',
  'unnecessary_import',
  'unnecessary_null_comparison',
  'unnecessary_cast',
  'unnecessary_type_check',
  'prefer_final_locals',
  'prefer_const_constructors',
  'prefer_const_declarations',
  'prefer_const_literals_to_create_immutables',
  'unnecessary_new',
  'unnecessary_const',
  'unnecessary_this',
  'unnecessary_lambdas',
  'unnecessary_brace_in_string_interps',
  'annotate_overrides',
  'avoid_print',
  'avoid_dynamic_calls',
  'avoid_redundant_argument_values',
  'public_member_api_docs',
  'use_build_context_synchronously',
  'unawaited_futures',
  'always_use_package_imports',
  'directives_ordering',
  'require_trailing_commas',
  'sort_constructors_first',
  'sort_pub_dependencies',
};

Set<String> knownRuleIds(Workspace ws) => _ruleIdsFrom(
  ws.exists('analysis_options.yaml') ? ws.read('analysis_options.yaml') : null,
);

Set<String> _ruleIdsFrom(String? optionsText) {
  final Set<String> out = <String>{...customLintIds, ...analyzerCoreIds};
  if (optionsText == null) {
    return out;
  }
  final Object? yaml;
  try {
    yaml = loadYaml(optionsText);
  } on YamlException {
    return out;
  }
  if (yaml is! YamlMap) {
    return out;
  }
  final Object? linter = yaml['linter'];
  final Object? rules = linter is YamlMap ? linter['rules'] : null;
  if (rules is YamlMap) {
    out.addAll(rules.keys.map((Object? k) => '$k'));
  } else if (rules is YamlList) {
    out.addAll(rules.map((Object? k) => '$k'));
  }
  final Object? analyzer = yaml['analyzer'];
  final Object? errors = analyzer is YamlMap ? analyzer['errors'] : null;
  if (errors is YamlMap) {
    out.addAll(errors.keys.map((Object? k) => '$k'));
  }
  return out;
}
