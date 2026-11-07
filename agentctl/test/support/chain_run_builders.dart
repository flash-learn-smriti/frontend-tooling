import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';

import '../_fixture.dart';
import 'fake_github.dart';
import 'mocks.dart';
import 'run_unit.dart';

/// A [ChainRun] over [u] wired to the given collaborator mocks and a real
/// [RunSupport].
ChainRun buildChainRun(
  RunUnit u, {
  required MockPreflight preflight,
  required MockStepPipeline pipeline,
  required MockChainGate gate,
  required MockReviewPipeline review,
  required MockWrapUp wrap,
  required MockHaltReporter halts,
  required MockGitHubReporter reporter,
  MockBudgetGuard? budget,
}) => ChainRun(
  ctx: u.ctx,
  store: u.store,
  ws: u.ws,
  paths: u.paths,
  ledger: u.ledger,
  status: u.status,
  preflighter: preflight,
  pipeline: pipeline,
  chainGate: gate,
  review: review,
  wrap: wrap,
  haltReporter: halts,
  budgetGuard: budget ?? MockBudgetGuard(),
  dependencies: MockDependencies(),
  reporter: reporter,
  support: RunSupport(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    repo: MockRepo(),
    infra: InfraRetry(clock: u.clock),
    status: u.status,
    clock: u.clock,
  ),
);

/// A [WrapUp] over [u] wired to the given collaborators and a real
/// [RunSupport].
WrapUp buildWrapUp(
  RunUnit u, {
  required FakeGitHub github,
  required MockAgentLauncher agents,
  required MockCommitter committer,
  required MockRunRecords records,
  required MockGitHubReporter reporter,
  required MockLessons lessons,
  MockGitRepositoryInterface? git,
}) {
  final repo = Repo(
    u.ws,
    environment: const {},
    git: git ?? MockGitRepositoryInterface(),
  );
  return WrapUp(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    repo: repo,
    ledger: u.ledger,
    github: github,
    status: u.status,
    clock: u.clock,
    agents: agents,
    committer: committer,
    support: RunSupport(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      repo: repo,
      infra: InfraRetry(clock: u.clock),
      status: u.status,
      clock: u.clock,
    ),
    records: records,
    reporter: reporter,
    lessons: lessons,
  );
}

/// The two-chain plan (chains 01 with two steps and 02 with one) the wrap-up
/// tests run over.
Plan twoChainPlan() {
  const dir1 = 'docs/specs/topic/chains/01-first';
  const dir2 = 'docs/specs/topic/chains/02-second';
  Step step(String dir, String id) =>
      Step.parse('$dir/$id-first.md', stepFile(id: id));
  return Plan(
    'topic',
    'docs/specs/topic',
    [
      Chain(1, dir1, [step(dir1, '01-01'), step(dir1, '01-02')]),
      Chain(2, dir2, [step(dir2, '02-01')]),
    ],
    {},
    [],
    format: 2,
  );
}
