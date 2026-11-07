import 'package:path/path.dart' as p;

import '../../chain/domain/entities/budgets.dart';
import '../../core/failure_bridge.dart';
import '../../workspace/domain/repositories/config_repository_interface.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/workspace.dart';
import 'entities/package_baseline.dart';
import 'format3_rules.dart';
import 'format4_rules.dart';
import 'identifier_rules.dart';
import 'package_baselines.dart';
import 'spec.dart';
import 'step_rules.dart';
import 'step_size_rules.dart';

/// [planIssues] measured from [packageBaselines].
Future<List<String>> planIssuesAtBase(
  Workspace ws,
  Plan plan, {
  Budgets? budgets,
  required ConfigRepositoryInterface config,
  required GitRepositoryInterface git,
  Set<String> done = const {},
}) async => plan.format >= 3
    ? planIssues(
        ws,
        plan,
        budgets: budgets,
        config: config,
        baselines: await packageBaselines(ws, plan, git: git),
        done: done,
      )
    : planIssues(ws, plan, budgets: budgets, config: config, done: done);

/// Every problem that would stop the workflow from running [plan] mechanically.
/// Steps in [done] have already run, so files they read are no longer
/// measured: later steps may have grown them.
List<String> planIssues(
  Workspace ws,
  Plan plan, {
  Budgets? budgets,
  required ConfigRepositoryInterface config,
  Map<String, PackageBaseline>? baselines,
  Set<String> done = const {},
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
      final ran = done.contains(step.id);
      issues.addAll(
        stepIssues(ws, plan, step, expectedId: expected, measure: !ran),
      );
      if (!ran && !step.isHuman && step.fields.isNotEmpty) {
        issues.addAll(
          sizeIssues(ws, plan, step, budgets ?? config.budgets().orThrow()),
        );
      }
    }
  }
  if (plan.format >= 3) {
    issues.addAll(
      format3Issues(
        plan,
        planMd: ws.read('${plan.dir}/plan.md'),
        baselines: baselines ?? _workingTreeBaselines(ws, plan),
        workspacePackages: {for (final m in ws.members()) p.posix.basename(m)},
      ),
    );
  } else {
    for (final chain in plan.chains) {
      for (final step in chain.steps) {
        if (step.fields.containsKey('version') ||
            step.fields.containsKey('deps')) {
          issues.add(
            '${step.path}: version: and deps: need format: 3 in plan.md',
          );
        }
      }
    }
  }
  if (plan.format >= 4) issues.addAll(format4Issues(ws, plan));
  return issues;
}

/// Each named package's pubspec as it is on disk.
Map<String, PackageBaseline> _workingTreeBaselines(Workspace ws, Plan plan) {
  final out = <String, PackageBaseline>{};
  for (final chain in plan.chains) {
    for (final step in chain.steps) {
      for (final name in step.packages) {
        final dir = ws.packageDir(name);
        if (dir == null) continue;
        PackageBaseline.fromPubspec(ws.read('$dir/pubspec.yaml'))
            .fold((_) {}, (b) => out[name] = b);
      }
    }
  }
  return out;
}

/// A chain is run wholly by agents or wholly by hand.
List<String> runnerIssues(Plan plan) => [
  for (final chain in plan.chains)
    if (chain.steps.any((s) => s.isHuman) && chain.steps.any((s) => !s.isHuman))
      '${chain.dir}: mixes runner human and agent steps',
];
