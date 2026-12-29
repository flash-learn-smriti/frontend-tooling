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
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

// quality-ignore: parameter-count — the check entry points take independent injected collaborators and options; a bag type would hide which caller sets which.
// quality-ignore: dependency-fan-out — the checks class is the one place that joins config, budgets and the workspace for the per-section checks.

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
  final List<String> issues = <String>[
    ...plan.issues,
    ..._planHeaderIssues(ws, plan, config),
    ..._PlanChecks(ws, plan, config, budgets, done).chains(),
    ...coveredTestIssues(ws, plan, done: done),
    ...testImportIssues(ws, plan, done: done),
    ...plan.format >= 3
        ? _format3Branch(ws, plan, baselines)
        : _legacyVersionIssues(plan),
  ];
  if (plan.format >= 4) {
    issues.addAll(_format4Branch(ws, plan));
  }
  return issues;
}

List<String> _planHeaderIssues(
  Workspace ws,
  Plan plan,
  ConfigRepositoryInterface config,
) {
  final List<String> issues = <String>[];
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
  return issues;
}

final class _PlanChecks {
  const _PlanChecks(
    this._ws,
    this._plan,
    this._config,
    this._budgets,
    this._done,
  );

  final Workspace _ws;
  final Plan _plan;
  final ConfigRepositoryInterface _config;
  final Budgets? _budgets;
  final Set<String> _done;

  List<String> chains() => <String>[
    for (final (int i, Chain chain) in _plan.chains.indexed)
      ..._chain(i, chain),
  ];

  List<String> _chain(int index, Chain chain) => <String>[
    if (chain.number != index + 1)
      '${chain.dir}: expected chain ${index + 1}, found ${chain.tag}',
    if (chain.steps.isEmpty) '${chain.dir}: no steps',
    for (final (int j, Step step) in chain.steps.indexed)
      ..._step(chain, j, step),
  ];

  List<String> _step(Chain chain, int index, Step step) {
    final String expected =
        '${chain.tag}-${(index + 1).toString().padLeft(2, '0')}';
    final bool ran = _done.contains(step.id);
    return <String>[
      ...stepIssues(_ws, _plan, step, expectedId: expected, measure: !ran),
      if (!ran && !step.isHuman && step.fields.isNotEmpty)
        ..._agentStepIssues(step),
    ];
  }

  List<String> _agentStepIssues(Step step) => <String>[
    ...sizeIssues(_ws, _plan, step, _budgets ?? _config.budgets().orThrow()),
    ...lessonIssues(_ws, _plan, step),
  ];
}

List<String> _format3Branch(
  Workspace ws,
  Plan plan,
  Map<String, PackageBaseline>? baselines,
) => format3Issues(
  plan,
  planMd: ws.read('${plan.dir}/plan.md'),
  baselines: baselines ?? _workingTreeBaselines(ws, plan),
  workspacePackages: <String>{
    for (final String m in ws.members()) p.posix.basename(m),
  },
);

List<String> _legacyVersionIssues(Plan plan) => <String>[
  for (final Chain chain in plan.chains)
    for (final Step step in chain.steps)
      if (step.fields.containsKey('version') || step.fields.containsKey('deps'))
        '${step.path}: version: and deps: need format: 3 in plan.md',
];

List<String> _format4Branch(Workspace ws, Plan plan) => <String>[
  ...format4Issues(ws, plan),
  ...boundaryCoverIssues(plan, <String>{
    for (final LinkedNote n in specNotes(ws, plan))
      if (n.kind == 'behaviour' && n.id != null) n.id!,
  }),
];

Map<String, PackageBaseline> _workingTreeBaselines(Workspace ws, Plan plan) {
  final Map<String, PackageBaseline> out = <String, PackageBaseline>{};
  for (final String name in _stepPackageNames(plan)) {
    final String? dir = ws.packageDir(name);
    if (dir == null) {
      continue;
    }
    if (PackageBaseline.fromPubspec(ws.read('$dir/pubspec.yaml'))
        case Right<Failure, PackageBaseline>(value: final PackageBaseline b)) {
      out[name] = b;
    }
  }
  return out;
}

Iterable<String> _stepPackageNames(Plan plan) => plan.chains
    .expand((Chain chain) => chain.steps)
    .expand((Step step) => step.packages);

List<String> runnerIssues(Plan plan) => <String>[
  for (final Chain chain in plan.chains)
    if (chain.steps.any((Step s) => s.isHuman) &&
        chain.steps.any((Step s) => !s.isHuman))
      '${chain.dir}: mixes runner human and agent steps',
];
