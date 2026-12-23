import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/boundary_cover_rules.dart';
import 'package:agentctl/src/plan/domain/covered_test_rules.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/format3_rules.dart';
import 'package:agentctl/src/plan/domain/format4_rules.dart';
import 'package:agentctl/src/plan/domain/identifier_rules.dart';
import 'package:agentctl/src/plan/domain/lessons/lesson_rules.dart';
import 'package:agentctl/src/plan/domain/package_baselines.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/plan/domain/step_size_rules.dart';
import 'package:agentctl/src/plan/domain/test_import_rules.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

Future<List<String>> planIssuesAtBase(
  Workspace ws,
  Plan plan, {
  required ConfigRepositoryInterface config,
  required GitRepositoryInterface git,
  Budgets? budgets,
  Set<String> done = const <String>{},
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

/// ponytail: Steps in `done` are no longer measured, so later steps may have
/// grown the files they read past their limits.
List<String> planIssues(
  Workspace ws,
  Plan plan, {
  required ConfigRepositoryInterface config,
  Budgets? budgets,
  Map<String, PackageBaseline>? baselines,
  Set<String> done = const <String>{},
}) {
  final List<String> issues = <String>[...plan.issues];
  if (plan.chains.isEmpty) {
    issues.add('${plan.dir}: no chains');
  }
  if (plan.format < 2 && ws.exists('${plan.dir}/plan.md')) {
    issues.add(
      '${plan.dir}/plan.md: format 1 plans are retired; set format: 2',
    );
  }
  issues
    ..addAll(runnerIssues(plan))
    ..addAll(identifierIssues(ws, plan));
  config.forbidGlobal().match((Failure f) => issues.add(f.message), (_) {});

  for (final (int i, Chain chain) in plan.chains.indexed) {
    if (chain.number != i + 1) {
      issues.add('${chain.dir}: expected chain ${i + 1}, found ${chain.tag}');
    }
    if (chain.steps.isEmpty) {
      issues.add('${chain.dir}: no steps');
    }
    for (final (int j, Step step) in chain.steps.indexed) {
      final String expected =
          '${chain.tag}-${(j + 1).toString().padLeft(2, '0')}';
      final bool ran = done.contains(step.id);
      issues.addAll(
        stepIssues(ws, plan, step, expectedId: expected, measure: !ran),
      );
      if (!ran && !step.isHuman && step.fields.isNotEmpty) {
        issues
          ..addAll(
            sizeIssues(ws, plan, step, budgets ?? config.budgets().orThrow()),
          )
          ..addAll(lessonIssues(ws, plan, step));
      }
    }
  }
  issues
    ..addAll(coveredTestIssues(ws, plan, done: done))
    ..addAll(testImportIssues(ws, plan, done: done));
  if (plan.format >= 3) {
    issues.addAll(
      format3Issues(
        plan,
        planMd: ws.read('${plan.dir}/plan.md'),
        baselines: baselines ?? _workingTreeBaselines(ws, plan),
        workspacePackages: <String>{
          for (final String m in ws.members()) p.posix.basename(m),
        },
      ),
    );
  } else {
    for (final Chain chain in plan.chains) {
      for (final Step step in chain.steps) {
        if (step.fields.containsKey('version') ||
            step.fields.containsKey('deps')) {
          issues.add(
            '${step.path}: version: and deps: need format: 3 in plan.md',
          );
        }
      }
    }
  }
  if (plan.format >= 4) {
    issues
      ..addAll(format4Issues(ws, plan))
      ..addAll(
        boundaryCoverIssues(plan, <String>{
          for (final LinkedNote n in specNotes(ws, plan))
            if (n.kind == 'behaviour' && n.id != null) n.id!,
        }),
      );
  }
  return issues;
}

Map<String, PackageBaseline> _workingTreeBaselines(Workspace ws, Plan plan) {
  final Map<String, PackageBaseline> out = <String, PackageBaseline>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      for (final String name in step.packages) {
        final String? dir = ws.packageDir(name);
        if (dir == null) {
          continue;
        }
        PackageBaseline.fromPubspec(ws.read('$dir/pubspec.yaml'))
            .fold((_) {}, (PackageBaseline b) => out[name] = b);
      }
    }
  }
  return out;
}

List<String> runnerIssues(Plan plan) => <String>[
  for (final Chain chain in plan.chains)
    if (chain.steps.any((Step s) => s.isHuman) &&
        chain.steps.any((Step s) => !s.isHuman))
      '${chain.dir}: mixes runner human and agent steps',
];
