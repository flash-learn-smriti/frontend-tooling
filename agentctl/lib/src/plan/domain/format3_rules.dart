import '../../spec.dart';
import 'dep_state_rules.dart';
import 'deps_rules.dart';
import 'entities/package_baseline.dart';
import 'version_rules.dart';
import 'versions_table.dart';

/// Every format-3 rule over [plan].
List<String> format3Issues(
  Plan plan, {
  required String planMd,
  required Map<String, PackageBaseline> baselines,
  required Set<String> workspacePackages,
}) => [
  for (final chain in plan.chains)
    for (final step in chain.steps)
      for (final issue in depsShapeIssues(
        step,
        workspacePackages: workspacePackages,
      ))
        '${step.path}: $issue',
  ...stepVersionIssues(plan, baselines),
  ...versionsTableIssues(plan, planMd, baselines),
  ...depStateIssues(plan, baselines),
];
