import 'package:agentctl/src/plan/domain/dep_state_rules.dart';
import 'package:agentctl/src/plan/domain/deps_rules.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/version_rules.dart';
import 'package:agentctl/src/plan/domain/versions_table.dart';

List<String> format3Issues(
  Plan plan, {
  required String planMd,
  required Map<String, PackageBaseline> baselines,
  required Set<String> workspacePackages,
}) => <String>[
  for (final Chain chain in plan.chains)
    for (final Step step in chain.steps)
      for (final String issue in depsShapeIssues(
        step,
        workspacePackages: workspacePackages,
      ))
        '${step.path}: $issue',
  ...stepVersionIssues(plan, baselines),
  ...versionsTableIssues(plan, planMd, baselines),
  ...depStateIssues(plan, baselines),
];
