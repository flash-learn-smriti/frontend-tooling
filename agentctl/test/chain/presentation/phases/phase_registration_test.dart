import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/deps_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/mutation_phase.dart';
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

// lint-allow: smriti/test-mirror — DI wiring of the seven step phases across run scope and pipeline
void main() {
  late GetIt scope;

  setUp(() {
    final RunUnit u = RunUnit();
    final MockGitRepositoryInterface git = MockGitRepositoryInterface();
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
      repo: Repo(u.ws, environment: const <String, String>{}, git: git),
      runner: FakeRunner((AgentSpec spec) => throw StateError('no agent runs')),
      gates: FakeGates(),
      launcher: RunShLauncher(u.shell, u.paths),
      status: u.status,
      clock: u.clock,
    );
  });

  test('the run scope holds six phases, one of each kind (A5)', () {
    final Iterable<Phase> phases = scope.getAll<Phase>();
    expect(phases, hasLength(7));
    expect(phases.map((Phase p) => p.runtimeType).toSet(), <Type>{
      DepsPhase,
      RedPhase,
      GreenPhase,
      MutationPhase,
      SnapPhase,
      PolishPhase,
      CheckPhase,
    });
  });

  test(
    'the step pipeline of the run scope holds the phases in that order (A5)',
    () {
      final List<Phase> phases = scope<StepPipeline>().phases;
      expect(phases.map((Phase p) => p.runtimeType).toList(), <Type>[
        DepsPhase,
        RedPhase,
        GreenPhase,
        MutationPhase,
        SnapPhase,
        PolishPhase,
        CheckPhase,
      ]);
      expect(phases.map((Phase p) => p.order).toList(), <int>[
        5,
        10,
        20,
        25,
        30,
        40,
        50,
      ]);
    },
  );
}
