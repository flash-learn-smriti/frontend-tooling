import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart' show Supervisor;
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

import '../_fixture.dart';
import 'fake_clock.dart';
import 'recording_shell.dart';

/// The shared setup of a solitary unit test of a chain-run collaborator: a
/// run's context, state and state files over memory.
class RunUnit {
  RunUnit({
    Plan? plan,
    int chainNumber = 1,
    Budgets budgets = const Budgets(),
    LadderConfig ladder = const LadderConfig(),
    bool selfHosting = false,
    bool retry = false,
    GateOverride? gateOverride,
    TrustedRoot? root,
    BoardRepositoryInterface? board,
    Supervisor? supervisor,
  }) : plan = plan ?? _defaultPlan() {
    ws = Workspace('/w', shell, files: files);
    paths = StatePaths('/state', files: files);
    ledger = Ledger(
      paths.ledger(chainNumber.toString().padLeft(2, '0')),
      files: files,
      clock: clock,
    );
    status = StatusFile(paths.status, clock: clock, files: files, pid: 42);
    ctx = RunContext(
      topic: 'topic',
      chainNumber: chainNumber,
      selfHosting: selfHosting,
      budgets: budgets,
      ladderConfig: ladder,
      sdk: '/sdk',
      retry: retry,
      historyPath: '/state/history.jsonl',
      log: log.add,
      started: clock.now(),
      gateOverride: gateOverride,
      root: root,
      board: board,
      supervisor: supervisor,
      resolveDependencies: () async {},
      checkSdk: () async => [],
    );
    store = RunStateStore(
      RunState(
        baseRef: 'origin/feat-topic',
        prBase: 'feat-topic',
        plan: this.plan,
        chain: this.plan.chains.firstWhere((c) => c.number == chainNumber),
        pendingOverride: gateOverride,
      ),
    );
  }

  final Plan plan;
  final files = MemoryFileStore();
  final shell = RecordingShell();
  final clock = FakeClock(start: DateTime.utc(2026, 10, 1, 9));
  final log = <String>[];
  late final Workspace ws;
  late final StatePaths paths;
  late final Ledger ledger;
  late final StatusFile status;
  late final RunContext ctx;
  late final RunStateStore store;

  static Plan _defaultPlan() {
    const dir = 'docs/specs/topic/chains/01-first';
    Step step(String id) => Step.parse('$dir/$id-first.md', stepFile(id: id));
    return Plan(
      'topic',
      'docs/specs/topic',
      [
        Chain(1, dir, [step('01-01'), step('01-02')]),
      ],
      {},
      [],
      format: 2,
    );
  }

  /// The plan's step [id].
  Step step(String id) =>
      [for (final c in plan.chains) ...c.steps].firstWhere((s) => s.id == id);

  /// Writes [s]'s file and its package into the workspace.
  void seed(Step s, [String? text]) {
    files
      ..write('/w/${s.path}', text ?? stepFile(id: s.id))
      ..write('/w/packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.0\n');
  }

  /// Appends a commit of [step] and [phase] to the store's commits.
  void commit(
    String sha,
    String step,
    String phase, {
    String? subject,
    String chain = '01',
    String review = '',
    String finding = '',
    DateTime? time,
  }) {
    store.update(
      (s) => s.copyWith(
        commits: [
          ...s.commits,
          TrailerCommit(sha, subject ?? '$step $phase', {
            'Topic': 'topic',
            'Chain': chain,
            'Step': step,
            'Phase': phase,
            'Review': review,
            'Finding': finding,
          }, time: time),
        ],
      ),
    );
  }
}
