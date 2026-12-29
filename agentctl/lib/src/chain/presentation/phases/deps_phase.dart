import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/deps_applier.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart' show GateError;
import 'package:agentctl/src/gates/domain/solve_conflict.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — DepsPhase wires the dependency installer to infra and host lookups

@LazySingleton(as: Phase, scope: 'run')
class DepsPhase with RunAccess implements Phase {
  DepsPhase({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.committer,
    required this.dependencies,
    required this.infra,
    required this.host,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Committer committer;
  final Dependencies dependencies;
  final InfraRetry infra;
  final HostEnvironment host;

  @override
  int get order => 5;

  @override
  bool appliesTo(Step s) => s.declaresDeps;

  @override
  bool isDone(Step s) => has('deps', step: s.id);

  @override
  Future<void> run(Step s, {bool gateFirst = false}) async {
    try {
      await infra.run('pub add', () async {
        final Either<Failure, Unit> r = await DepsApplier(
          ws,
          sdk: sdk,
          host: host,
        ).apply(s);
        r.match(
          (Failure f) => throw GateError(f.message, transient: f.transient),
          (_) {},
        );
      });
    } on InfraFailure {
      rethrow;
    } on GateError catch (e) {
      if (unresolvable(e.message)) {
        throw Halt(
          '${s.id} deps',
          "plan defect: the step's deps: do not resolve with the workspace",
          details: e.message,
          step: s.id,
        );
      }
      throw Halt(
        '${s.id} deps',
        "the step's deps: or version: could not be applied",
        details: e.message,
        step: s.id,
      );
    }
    await dependencies.resolve('${s.id} deps');
    await committer.commitPhase(
      subject: 'build${scopeOf(s)}: ${s.id} deps and version',
      trailers: trailersFor('deps', step: s.id),
      scope: CommitScope(
        allowed: (String p) =>
            p == 'pubspec.lock' ||
            dirsOf(ws, s).any((String d) => p == '$d/pubspec.yaml'),
      ),
    );
  }
}
