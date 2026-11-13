import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/deps_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/polish_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/snap_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/chain/presentation/run/chain_run_scope.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Repo;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late GetIt scope;

  setUp(() {
    final u = RunUnit();
    final git = MockGitRepositoryInterface();
    scope = GetIt.asNewInstance();
    configureDependencies(scope);
    pushRunScope(
      scope,
      ws: u.ws,
      retry: () => InfraRetry(clock: u.clock),
      paths: u.paths,
      ledger: u.ledger,
    );
    pushChainRunScope(
      scope,
      ctx: u.ctx,
      initial: u.store.value,
      git: git,
      github: FakeGitHub(),
      repo: Repo(u.ws, environment: const {}, git: git),
      runner: FakeRunner((spec) => throw StateError('no agent runs')),
      gates: FakeGates(),
      launcher: RunShLauncher(u.shell, u.paths),
      status: u.status,
      clock: u.clock,
    );
  });

  test('the run scope holds six phases, one of each kind (A5)', () {
    final phases = scope.getAll<Phase>();
    expect(phases, hasLength(6));
    expect(phases.map((p) => p.runtimeType).toSet(), {
      DepsPhase,
      RedPhase,
      GreenPhase,
      SnapPhase,
      PolishPhase,
      CheckPhase,
    });
  });

  test(
    'the step pipeline of the run scope holds the phases in that order (A5)',
    () {
      final phases = scope<StepPipeline>().phases;
      expect(phases.map((p) => p.runtimeType).toList(), [
        DepsPhase,
        RedPhase,
        GreenPhase,
        SnapPhase,
        PolishPhase,
        CheckPhase,
      ]);
      expect(phases.map((p) => p.order).toList(), [5, 10, 20, 30, 40, 50]);
    },
  );
}
