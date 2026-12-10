import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/chain/presentation/agents/plan_amender.dart';
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart';
import 'package:agentctl/src/chain/presentation/gates/clone_stage.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/phases/gate_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/red_probe.dart';
import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/report/spec_issues.dart';
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart';
import 'package:agentctl/src/chain/presentation/review/review_diffs.dart';
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart';
import 'package:agentctl/src/chain/presentation/review/review_poster.dart';
import 'package:agentctl/src/chain/presentation/review/skeptic.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/plan_checker.dart';
import 'package:agentctl/src/chain/presentation/run/preflight.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:mocktail/mocktail.dart';

class MockClock extends Mock implements Clock {}

class MockFileStore extends Mock implements FileStore {}

class MockProcessControl extends Mock implements ProcessControl {}

class MockConfigRepositoryInterface extends Mock
    implements ConfigRepositoryInterface {}

class MockGitRepositoryInterface extends Mock
    implements GitRepositoryInterface {}

class MockGitHubRepositoryInterface extends Mock
    implements GitHubRepositoryInterface {}

class MockBoardRepositoryInterface extends Mock
    implements BoardRepositoryInterface {}

class MockAgentRunner extends Mock implements AgentRunner {}

class MockRunSupport extends Mock implements RunSupport {}

class MockBudgetGuard extends Mock implements BudgetGuard {}

class MockAgentLauncher extends Mock implements AgentLauncher {}

class MockRunRecords extends Mock implements RunRecords {}

class MockLadder extends Mock implements Ladder {}

class MockLadderAttempt extends Mock implements LadderAttempt {}

class MockArbiter extends Mock implements Arbiter {}

class MockGateRunner extends Mock implements GateRunner {}

class MockPhase extends Mock implements Phase {}

class MockCommitter extends Mock implements Committer {}

class MockRepo extends Mock implements Repo {}

class MockSpecIssues extends Mock implements SpecIssues {}

class MockGitHubReporter extends Mock implements GitHubReporter {}

class MockDependencies extends Mock implements Dependencies {}

class MockPlanChecker extends Mock implements PlanChecker {}

class MockLessons extends Mock implements Lessons {}

class MockReviewDiffs extends Mock implements ReviewDiffs {}

class MockSkeptic extends Mock implements Skeptic {}

class MockReviewPoster extends Mock implements ReviewPoster {}

class MockFindingFixer extends Mock implements FindingFixer {}

class MockSandboxLauncher extends Mock implements SandboxLauncher {}

class MockChainGate extends Mock implements ChainGate {}

class MockCloneStage extends Mock implements CloneStage {}

class MockPreflight extends Mock implements Preflight {}

class MockStepPipeline extends Mock implements StepPipeline {}

class MockReviewPipeline extends Mock implements ReviewPipeline {}

class MockWrapUp extends Mock implements WrapUp {}

class MockHaltReporter extends Mock implements HaltReporter {}

class MockSupervisor extends Mock implements Supervisor {}

class MockPlanAmender extends Mock implements PlanAmender {}

class MockGateDisputes extends Mock implements GateDisputes {}

class MockRedProbe extends Mock implements RedProbe {}

class MockTreeCopier extends Mock implements TreeCopier {}

class MockSpecDisputes extends Mock implements SpecDisputes {}
