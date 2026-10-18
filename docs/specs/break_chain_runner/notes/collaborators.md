---
tags:
  - spec-note
topic: break_chain_runner
kind: term
---
# Collaborators

The classes `ChainRun` splits into, what each takes from `run_chain.dart`, and its field
name in `ChainRun`. Paths are under `tool/agentctl/lib/src/chain/presentation/`.

## Facts

| Class (field) | File | Takes |
| --- | --- | --- |
| `RunSupport` (`support`) | `run/run_support.dart` | `_quiet`, `_display`, `_sleep`, `_requireProtected`, `_markGatePhase`, `_readAgentctl`, `_date` |
| `Committer` (`committer`) | `run/committer.dart` | `refreshCommits`, `chainBase`, `commitPhase`, `_agentctlCodegen` |
| `RunRecords` (`records`) | `run/run_records.dart` | `_reviewState`, `_allDisputes`, `_disputes`, `_saveDisputes`, `_reviewTallies` |
| `GitHubReporter` (`reporter`) | `report/github_reporter.dart` | `renderBody`, `syncGitHub`, `_ensureLabel`, `blobUrl`, `goldenLinks`, `refreshFeaturePr` |
| `Dependencies` (`dependencies`) | `run/dependencies.dart` | `_resolve`, `_pubGet`, `_dependencyHalt`, the `resolveDependencies` / `checkSdk` defaults |
| `GateRunner` (`gateRunner`) | `gates/gate_runner.dart` | `runGate`, `_spendOverride`, `offlineFailure`, `_gateOnce`, `_cacheFlag`, `_launchGate`, `_evidence` |
| `BudgetGuard` (`budgetGuard`) | `agents/budget_guard.dart` | `_checkBudget`, `tokenBudget`, `budgetFactor`, `_runs`, `_spent`, `_tooBig`, `reconcileLedger` |
| `AgentLauncher` (`agents`) | `agents/agent_launcher.dart` | `runAgent`, `_spec`, `runFixed`, `_warm`, `_freshSession`, `_saveInProgress` |
| `Arbiter` (`arbiter`) | `agents/arbiter.dart` | `arbitrate`, `diagnose`, `workSoFar`, `agentReport` |
| `LadderAttempt` (`attempts`) | `agents/ladder_attempt.dart` | `_attempt`, `_passed` |
| `Ladder` (`ladder`) | `agents/ladder.dart` | `climb`, the dispute key |
| `Lessons` (`lessons`) | `agents/lessons.dart` | `appendLessons`, `capLessons`, `_lessons` |
| `RedPhase` (`red`) | `phases/red_phase.dart` | `phaseRed`, `_characterizeHalt` |
| `GreenPhase` (`green`) | `phases/green_phase.dart` | `phaseGreen`, `redFix`, `openSpecDefect` |
| `SnapPhase` (`snap`), `PolishPhase` (`polish`) | `phases/snap_phase.dart`, `phases/polish_phase.dart` | `phaseSnap`; `phasePolish` |
| `CheckPhase` (`check`) | `phases/check_phase.dart` | `phaseCheck` |
| `StepPipeline` (`pipeline`) | `phases/step_pipeline.dart` | `runStep` |
| `ChainGate` (`chainGate`) | `gates/chain_gate.dart` | `runChainGate`, `runBench`, `_greenOrFix`, `_onlyTestsFail`, `_fixPackages` |
| `ReviewDiffs` (`diffs`) | `review/review_diffs.dart` | `_qualityBatches`, `_diffOf`, `_inlineDiff`, `_unitDiff`, `_batchLimit` |
| `Skeptic` (`skeptic`) | `review/skeptic.dart` | `challengeFindings`, `_rule`, `_skepticBrief` |
| `ReviewPoster` (`poster`) | `review/review_poster.dart` | `postReview`, `_findingComment`, `_missingInline` |
| `FindingFixer` (`fixer`) | `review/finding_fixer.dart` | `fixFinding`, `_defer`, `_discardAttempt`, `_replyDeferred` |
| `ReviewPipeline` (`review`) | `review/review_pipeline.dart` | `runReview`, `_settled`, `_fixedByCommit`, `conductReview`, `_reviewStep` |
| `HaltReporter` (`haltReporter`) | `run/halt_reporter.dart` | `reportHalt`, `_infraHalt`, `_crashHalt`, `recordInterrupt` |
| `WrapUp` (`wrap`) | `run/wrap_up.dart` | `wrapUp`, `_finishOnGitHub`, `_writeRunNotes`, `_recordActuals`, `progressFor`, `narrative` |
| `Preflight` (`preflighter`) | `run/preflight.dart` | `preflight`, `_checkHaltMemory`, `_hasStepCommits`, `_agentctlCode`, `_HaltRepeated` (public `HaltRepeated`) |

- Each is a class `with RunAccess`, `@LazySingleton(scope: 'run')` (a phase:
  `@LazySingleton(as: Phase, scope: 'run')`), taking named constructor parameters: `ctx`
  (`RunContext`), `store` (`RunStateStore`), the adapters its bodies use under the field
  names `ChainRun` has today (`ws`, `paths`, `ledger`, `git`, `repo`, `github`, `runner`,
  `gates`, `launcher`, `infra`, `status`, `clock`), and the collaborators it calls.
- The table is in dependency order; each calls only collaborators above it, never `ChainRun`.
- A method a moved body calls that is private today becomes public on its new class: drop
  the underscore (`_display` → `display`, `_sleep` → `sleep`, `_quiet` → `quiet`). Private
  constants and statics the moved bodies use move with them.

## Decisions

D5, D8, D9, D10
