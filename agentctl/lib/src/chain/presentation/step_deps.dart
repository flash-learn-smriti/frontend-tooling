import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/deps_applier.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/gates/domain/solve_conflict.dart'
    show unresolvable;
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Repo;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';

// quality-ignore: parameter-count — the deps gate takes independent collaborators and an optional SDK path from its command, none of which groups with another
Future<GateResult> stepDeps(
  Workspace ws,
  String topic,
  String id, {
  required RepoFor repoFor,
  required HostEnvironment host,
  required Clock clock,
  String? sdk,
}) async {
  final Plan plan = Plan.load(ws, topic);
  final Step step = plan.step(id);
  if (!step.isHuman) {
    throw GateError("step-deps applies human steps; run-chain applies $id's");
  }
  if (!step.declaresDeps) {
    return GateResult(
      'step-deps',
      ok: true,
      summary: '$id declares neither deps: nor version:',
    );
  }
  final Repo repo = repoFor(ws);
  final List<String> done = await repo.gitRepository.trailerCommits(
    <String, String>{
      'Topic': RegExp.escape(topic),
      'Step': RegExp.escape(id),
      'Phase': 'deps',
    },
  ).orThrow();
  if (done.isNotEmpty) {
    return GateResult(
      'step-deps',
      ok: true,
      summary: 'deps: and version: of $id are already applied',
    );
  }
  final Either<Failure, Unit> applied = await DepsApplier(
    ws,
    sdk: sdk,
    host: host,
  ).apply(step);
  final Failure? failure = applied.match((Failure f) => f, (_) => null);
  if (failure != null) {
    return GateResult(
      'step-deps',
      ok: false,
      summary: unresolvable(failure.message)
          ? 'plan defect: deps: of $id do not resolve with the workspace'
          : 'deps: and version: of $id could not be applied',
      data: <String, Object?>{'tail': failure.message},
    );
  }
  final GateResult resolved = await deps(
    ws,
    sdk: sdk,
    selfHosting: plan.selfHosting,
    host: host,
    clock: clock,
    git: repo.gitRepository,
  );
  if (!resolved.ok) {
    return resolved;
  }
  final List<String> dirs = dirsOf(ws, step);
  bool inDeps(String p) =>
      p == 'pubspec.lock' || dirs.any((String d) => p == '$d/pubspec.yaml');
  await repo.commit(
    subject: 'build${scopeOf(step)}: $id deps and version',
    trailers: <String, String>{
      'Topic': topic,
      'Chain': id.substring(0, 2),
      'Step': id,
      'Phase': 'deps',
    },
    scope: CommitScope(allowed: inDeps, include: (Change c) => inDeps(c.path)),
  );
  return GateResult(
    'step-deps',
    ok: true,
    summary: 'applied deps: and version: of $id',
  );
}
