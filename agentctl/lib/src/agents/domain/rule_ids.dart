import 'package:ws_runner/ws_runner.dart';

const String _ruleTagPrefix = 'smriti/';

final Set<String> shippedRuleIds = <String>{
  for (final LintRule rule in defaultLintRules()) rule.id,
  for (final ChangeRule rule in defaultChangeRules()) rule.id,
  lintAllowId,
};

bool isRuleTag(String rule) => rule.startsWith(_ruleTagPrefix);

bool isShippedRule(String rule) => shippedRuleIds.contains(rule);

bool isProposedRule(String rule) => isRuleTag(rule) && !isShippedRule(rule);

String shippedRuleList() => (shippedRuleIds.toList()..sort()).join(', ');

String? ruleCovering(String lesson) {
  final String lower = lesson.toLowerCase();
  for (final LessonCovering rule in <LessonCovering>[
    ...defaultLintRules(),
    ...defaultChangeRules(),
  ]) {
    for (final String keyword in rule.covers) {
      if (lower.contains(keyword.toLowerCase())) {
        return '${rule.id} covers "$keyword"';
      }
    }
  }
  return null;
}
