import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:yaml/yaml.dart';

const Set<String> customLintIds = <String>{
  'smriti/agents-symbols',
  'smriti/analysis-include',
  'smriti/analytics-name',
  'smriti/arb-bn-script',
  'smriti/arb-descriptions',
  'smriti/arb-parity',
  'smriti/arb-unused',
  'smriti/bloc-barrel-import',
  'smriti/bloc-deps',
  'smriti/bloc-handlers',
  'smriti/bloc-layout',
  'smriti/called-zero',
  'smriti/caret-constraint',
  'smriti/catch-is-rethrow',
  'smriti/clock',
  'smriti/comments',
  'smriti/deleted-tests',
  'smriti/do-deletions',
  'smriti/domain-pure',
  'smriti/duplicate-test-double',
  'smriti/emit-after-await',
  'smriti/end-of-test-teardown',
  'smriti/enum-suffix',
  'smriti/enum-switch-wildcard',
  'smriti/expression-cast',
  'smriti/fallback-coverage',
  'smriti/fallback-values',
  'smriti/feature-anatomy',
  'smriti/file-class-match',
  'smriti/file-length',
  'smriti/finder-denylist',
  'smriti/freezed-models',
  'smriti/function-length',
  'smriti/gate-pattern-exception',
  'smriti/golden-config',
  'smriti/hard-coded-color',
  'smriti/hard-coded-layout',
  'smriti/hard-coded-type',
  'smriti/identity-expected',
  'smriti/ignore-allowlist',
  'smriti/intent-action-pair',
  'smriti/io-conditional',
  'smriti/left-to-null',
  'smriti/literal-ui-string',
  'smriti/no-nosuchmethod',
  'smriti/notification-bypass',
  'smriti/one-public-type',
  'smriti/page-structure',
  'smriti/page-view-suffix',
  'smriti/ponytail-known-gaps',
  'smriti/ponytail-removed',
  'smriti/prompt-stub',
  'smriti/pump-and-settle',
  'smriti/pure-entry',
  'smriti/random-bound',
  'smriti/raw-exception',
  'smriti/repository-either',
  'smriti/repository-interface-suffix',
  'smriti/step-scope',
  'smriti/stray-gitkeep',
  'smriti/stream-handle-error',
  'smriti/test-constants',
  'smriti/test-mirror',
  'smriti/test-name',
  'smriti/test-src-imports',
  'smriti/ui-config-local',
  'smriti/ui-config-shared',
  'smriti/unordered-matchers',
  'smriti/unused-dependency',
  'smriti/usecase-shape',
  'smriti/vacuous-asserts',
  'smriti/verify-once',
  'smriti/version-bump',
  'smriti/wall-clock-wait',
  'smriti/widget-test-real-bloc',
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

Set<String> knownRuleIds(Workspace ws) {
  final Set<String> out = <String>{...customLintIds, ...analyzerCoreIds};
  if (!ws.exists('analysis_options.yaml')) {
    return out;
  }
  final Object? yaml;
  try {
    yaml = loadYaml(ws.read('analysis_options.yaml'));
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
