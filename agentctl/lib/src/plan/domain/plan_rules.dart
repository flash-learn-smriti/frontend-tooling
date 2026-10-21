import '../../config.dart';
import '../../core/failure_bridge.dart';
import '../../spec.dart';
import '../../workspace.dart';
import '../../workspace/domain/repositories/config_repository_interface.dart';
import 'identifier_rules.dart';
import 'step_rules.dart';
import 'step_size_rules.dart';

/// Every problem that would stop the workflow from running [plan] mechanically.
List<String> planIssues(
  Workspace ws,
  Plan plan, {
  Budgets? budgets,
  required ConfigRepositoryInterface config,
}) {
  final issues = [...plan.issues];
  if (plan.chains.isEmpty) issues.add('${plan.dir}: no chains');
  if (plan.format < 2 && ws.exists('${plan.dir}/plan.md')) {
    issues.add(
      '${plan.dir}/plan.md: format 1 plans are retired; set format: 2',
    );
  }
  issues.addAll(runnerIssues(plan));
  issues.addAll(identifierIssues(ws, plan));
  config.forbidGlobal().match((f) => issues.add(f.message), (_) {});

  for (final (i, chain) in plan.chains.indexed) {
    if (chain.number != i + 1) {
      issues.add('${chain.dir}: expected chain ${i + 1}, found ${chain.tag}');
    }
    if (chain.steps.isEmpty) issues.add('${chain.dir}: no steps');
    for (final (j, step) in chain.steps.indexed) {
      final expected = '${chain.tag}-${(j + 1).toString().padLeft(2, '0')}';
      issues.addAll(stepIssues(ws, plan, step, expectedId: expected));
      if (!step.isHuman && step.fields.isNotEmpty) {
        issues.addAll(
          sizeIssues(ws, plan, step, budgets ?? config.budgets().orThrow()),
        );
      }
    }
  }
  return issues;
}

/// A chain is run wholly by agents or wholly by hand.
List<String> runnerIssues(Plan plan) => [
  for (final chain in plan.chains)
    if (chain.steps.any((s) => s.isHuman) && chain.steps.any((s) => !s.isHuman))
      '${chain.dir}: mixes runner human and agent steps',
];
