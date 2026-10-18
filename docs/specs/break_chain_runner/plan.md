---
tags:
  - spec
topic: break_chain_runner
format: 2
---
# Break chain runner — plan

Requirement: [[specs/break_chain_runner/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (its feature `agentctl_chain_run_split`). Builds on
[[specs/agentctl_repo/plan|agentctl_repo]] (the container, `Failure`, `orThrow()`, the
construction rule) and [[specs/agentctl_filesys/plan|agentctl_filesys]] (`FileStore`,
`LedgerRow`, freezed `InProgress`/`HaltRecord`), both on `dev` since #333.

Every chain is an agent chain on `tool/agentctl` under `self_hosting: true`; there is no human
chain. Every step is `tdd: refactor` except two `characterize` pins (01-02, 07-04).

- What moves where: [[specs/break_chain_runner/notes/collaborators|collaborators]],
  [[specs/break_chain_runner/notes/test_slices|test slices]].
- How a collaborator moves: [[specs/break_chain_runner/notes/move_rules|move rules]],
  [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].
- The shared state: [[specs/break_chain_runner/notes/run_context|RunContext]],
  [[specs/break_chain_runner/notes/run_state|RunState]],
  [[specs/break_chain_runner/notes/run_state_store|RunStateStore]],
  [[specs/break_chain_runner/notes/run_access|RunAccess]].
- Entities: [[specs/break_chain_runner/notes/finding|Finding]],
  [[specs/break_chain_runner/notes/review_state|ReviewState]],
  [[specs/break_chain_runner/notes/review_book|ReviewBook]],
  [[specs/break_chain_runner/notes/ladder_result|LadderResult]],
  [[specs/break_chain_runner/notes/step|Step]].
- Phases and wiring: [[specs/break_chain_runner/notes/phase|Phase]],
  [[specs/break_chain_runner/notes/step_pipeline|StepPipeline]],
  [[specs/break_chain_runner/notes/run_scope|run scope]],
  [[specs/break_chain_runner/notes/chain_run|ChainRun]],
  [[specs/break_chain_runner/notes/chain_run_harness|chain run harness]].

> [!note] Gate time
> `check` runs the test files a step changed plus those importing a changed `lib/` file
> directly: every step touches `run_chain.dart`, so the shrinking `run_chain_test.dart`
> (about 13 minutes at the start) runs at every check, under `step_gate_minutes: 40`. It is
> never in a `verify:`. Moved slices may be skipped by a later check (the harness isn't
> followed); the chain gate's full agentctl suite covers them.

## Decisions

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Flag | `self_hosting: true` added to requirements.md by the planner (the feature was started without `SELF_HOSTING=1`); `publish-plan` commits it. (user) |
| D2 | End state | `lib/src/orchestrator/run_chain.dart` is deleted; `ChainRun` lives in `lib/src/chain/presentation/chain_run.dart` at 400 lines or fewer, off the allowlist. (user) |
| D3 | Phase registration | Each phase is `@LazySingleton(as: Phase, scope: 'run')`; the container gets `@InjectableInit(allowMultipleRegistrations: true)` (a `ponytail:`: the generator's duplicate check is off for the whole container), and `pushRunScope` calls `enableRegisteringMultipleInstancesOfOneType()` before the generated `initRunScope()` (which doesn't); `StepPipeline` takes `getAll<Phase>()` and sorts by `Phase.order` (10 … 50), never by generated order. (user: getAll; planner: order, `StepPipeline` registered by hand in `pushChainRunScope`) |
| D4 | Pin before freezing | A `characterize` step (01-02) pins today's review-state JSON as literal strings before `Finding` and `ReviewState` change. (user) |
| D5 | Injection | Every collaborator is `@LazySingleton(scope: 'run')`, annotated in the step that creates it; `pushRunScope` opens the scope with the generated `initRunScope()` (07-01); `pushChainRunScope` in `chain/presentation/run/` registers `RunContext`, `RunStateStore`, the hand-built adapters and `StepPipeline` (07-02); `entry.dart` and the harness resolve `ChainRun` (07-03). (user: run scope; planner: lazy singletons, names) |
| D6 | Step | `Step` and `TestSpec` move to `lib/src/plan/domain/entities/step.dart`, freezed over today's fields (`path`, `fields`, `body`, `issues`; `file`, `cases`) with their getters; `spec.dart` re-exports them. (user) |
| D7 | Tests reach the run | Through `test/support/chain_run_harness.dart`. Moved tests keep driving `chainRun(…).run()`; `ChainRun` keeps one-line forwards for the members tests and `entry.dart` call (`preflight`, `reportHalt`, `syncGitHub`, `recordInterrupt`, `reconcileLedger`, `resolveDependencies`, `ledger`, `restartCode`, `infraCode`). (user: harness; planner: the forwards, since no test calls an inner method) |
| D8 | Placement | Entities in `chain/domain/entities/`; `phase.dart`, `chain_titles.dart`, `package_paths.dart`, `review_batches.dart` in `chain/domain/`; collaborators in `chain/presentation/{run,phases,agents,gates,review,report}/`. (user: presentation; planner: subfolders) |
| D9 | Collaborator set | The 27 classes of the collaborators note, which add `Preflight`, `Dependencies`, `BudgetGuard`, `AgentLauncher`, `ChainGate`, `Lessons`, `RunSupport`, `RunRecords` and `ReviewDiffs` to the brief's list. (user: no objection; planner, plan-critic: `LadderAttempt` split off `Ladder` to stay under 400 lines) |
| D10 | Migration | Until chain 07, `ChainRun` keeps its constructor and builds each collaborator in a `late final` field; moved bodies stay textually the same but for collaborator prefixes, dropped underscores and `RunAccess` names; no delegate is left behind except D7's forwards. 07-02 adds the injected constructor and keeps the hand wiring in `ChainRun.standalone`, which 07-03 deletes. (user: no objection) |
| D11 | RunAccess | A mixin over `ctx` and `store` exposing today's member names (private ones made public: `lastAgent`, `retryUnit`, `retryExhausted`, `haltStale`, `currentKey`, `interruptRecorded`, `pendingOverride`, `overrideReason`, `started`) plus `has`, `lastFor`, `nextUnit`, `trailersFor`, `inRunPackages`, `where` and the top-level `hasRed` (both needed before their users move); no getter for `ctx`'s two test hooks, which would clash with `ChainRun.resolveDependencies()`. *(planner, plan-critic)* |
| D12 | RunContext | Freezed: the constructor's per-run values, `started`, the nullable `board`, `supervisor`, `root`, `gateOverride` (GetIt cannot register null) and the `resolveDependencies` / `checkSdk` test hooks; `typedef Log` moves into it. *(planner)* |
| D13 | RunState | Freezed value of every mutable `ChainRun` member, in a plain `RunStateStore` (`value`, `update`). *(planner)* |
| D14 | Frozen entities | `Finding`, `ReviewState` hand-write JSON (`@Freezed(fromJson: false, toJson: false)`), byte for byte; a running review holds its state in a mutable `ReviewBook`; a finding read after an update is the returned copy. `LadderResult` freezed, no JSON. *(planner)* |
| D15 | Behaviour | None changes: commits, trailers, ledger rows, PR bodies, halt reports, state files and resume decisions are today's (A3, A6). (user) |
| D16 | Test slices | Whole top-level groups move to `test/chain/presentation/<group>/<collaborator>_test.dart` per the test slices note; what is left becomes `chain_run_test.dart` (07-05). *(planner)* |
| D17 | Verify | `dart analyze --fatal-infos`, `test/structure_test.dart` and the slices the step moves; `run_chain_test.dart` never ([[specs/break_chain_runner/notes/refactor_verify\|refactor verify]]). *(planner)* |
| D18 | Line cap | The `run_chain.dart` allowlist entry is deleted in the step where the file reaches 400 lines or fewer; 06-03, 07-03 and 07-05 list `line_cap.dart`; nothing is ever added. *(planner)* |
| D19 | Versions | `tool/agentctl` `0.59.*` → `0.60.0` (01-01), `0.61.0` (02-01), `0.62.0` (03-01), `0.63.0` (04-01), `0.64.0` (05-01), `0.65.0` (06-01), `0.66.0` (07-01): one minor per chain, in its first step only. *(planner)* |
| D20 | Codegen | A step that adds a freezed or injectable annotation commits the generated part and the regenerated container config; the implementer runs `dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root before its self-check. *(planner)* |
| D21 | Area imports | A collaborator imports another area only through its `domain/` (and legacy files); `BudgetGuard.tokenBudget` takes `required FileStore files` instead of today's `IoFileStore` default. *(planner)* |
| D22 | Out of scope | New behaviour; the gate commands; the test pyramid; the `GitHub`/`Board` typedefs; shrinking `entry.dart`; the `commonEnv` cycle; freezing `Plan`, `Chain`, `GateOutcome`, `AgentSpec`, `Role`, `Rung`, `TrailerCommit`. (user) |
| D23 | Property tests | None: `fuzz_support` depends on Flutter (app_style_structure D20). *(planner)* |
| D24 | Coverage | The chain gate's diff coverage doesn't measure agentctl; every moved line keeps the tests that covered it. *(planner)* |
| D25 | HaltRepeated | `_HaltRepeated` becomes public `HaltRepeated` in `preflight.dart`; `ChainRun._run` catches it. *(planner)* |
| D26 | Chain titles | `chainIssueTitle`, `titleOfChain`, `featureIssueNumber` move to `chain/domain/chain_titles.dart` (01-01), re-exported by `run_chain.dart` until 06-04 and 07-06 repoint their importers. *(planner)* |
| D27 | Lessons method | `ChainRun._lessons(role)` becomes `Lessons.forRole(role)` (a public `lessons` would read `lessons.lessons`). *(planner)* |
| D28 | Package guide | 07-07 updates the **Layout** section of `tool/agentctl/AGENTS.md` for the chain area and the harness. *(planner)* |
| D29 | Phase loop | `StepPipeline.run` is today's `runStep` made generic: skip a phase that doesn't apply or is done, else `run(s, gateFirst: human)` then `human = false`; snap and check ignore `gateFirst`, check is never done. *(planner)* |
| D30 | Stale findings | Once `Finding` is frozen, `challengeFindings` re-reads every finding by id (`current(f)`) before checking `challenged` or ruling it, so its local lists never hold stale copies (else a needless `-retry` skeptic runs and real verdicts are overwritten). *(planner, plan-critic)* |
| D31 | Date helper | `_date` moves to `RunSupport` (02-01): `Lessons` (03-05) and `WrapUp` (06-02) both use it. *(planner, plan-critic)* |

## Facts found while planning

### run_chain.dart today

- 3935 lines, allowlisted (`lib/src/core/layout/line_cap.dart`). Top level: `typedef Log`
  (:57), `Finding` (:60), `ReviewState` (:139), `reviewBatches` (:189), `LadderResult`
  (:222), `inAnyPackage` (:236), `ChainRun` (:242–3905), `_HaltRepeated` (:3907), `_lower`,
  `_type`, `chainIssueTitle`, `titleOfChain`, `featureIssueNumber` (:3911–3935).
- Mutable state of `ChainRun` (:330–390): `_override`, `_overrideReason`, `_lastAgent`,
  `_retryUnit`, `_retryExhausted`, `_haltStale`, `_key`, `_interruptRecorded`, `plan`/`chain`
  (`late final`), `baseRef`/`prBase` (`late`), `commits`, `pr`, `chainIssue`, `stackLine`,
  `featureIssue`, `lessonsAdded`, `_started`.
- Method blocks: commits and trailers :393–462; `run`/`_run` :464–520; halts :521–566;
  preflight :567–831; `reconcileLedger` :832; dependencies :892–924; step helpers :925–946;
  `runStep` :947; phases :969–1396; chain gate and bench :1397–1565; review :1566–2200;
  wrap-up :2201–2357; lessons :2360–2477; `narrative` :2478; `reportHalt` :2514; spec
  defect :2614; `blobUrl` :2649; `climb` :2675–2948; `workSoFar` :2962; `_attempt` :3006;
  budget :3070–3089, :3501–3549; `_spec`, `runFixed`, `arbitrate`, `diagnose`, `runAgent`
  :3101–3470; `_sleep` :3471; `_requireProtected` :3484; gates :3550–3719; `commitPhase`
  :3720; state files :3781–3802; `renderBody`, `syncGitHub`, `_display` :3803–3906.
- Finding/ReviewState mutation sites: `state.posted` :1579, `addFindings` :1649, :1686,
  `reviewed.add` :1651, :1687, `complete` :1691, `_rule` :1873–1875, `_defer` :2130–2131,
  `_replyDeferred` :2187.
- Importers in `lib/`: `agentctl.dart:43` (`restartCode`), `entry.dart:38` (the one
  construction, :540), `stack.dart:11` (`ChainRun.infraCode`, `chainIssueTitle`,
  `featureIssueNumber`), `tracking.dart:20`, `feature.dart:32` (titles), `pr_body.dart:8`
  (`ReviewState`, `titleOfChain`). `run_chain.dart:35` imports `entry.dart show commonEnv`.
- Its only `workspace/data/` import is `IoFileStore`, the default of `tokenBudget` (:3521).

### The tests today

- `test/run_chain_test.dart`: 6173 lines, 210 `test(` (211 at runtime: a `for` loop at
  :2203); harness :48–324, `main()` :326–6160, `_SpyFileStore` :6163. Almost every case
  drives `chainRun(…).run()`; the only members called directly are `preflight()`,
  `reportHalt`, `syncGitHub`, `recordInterrupt`, `reconcileLedger`, `resolveDependencies`,
  `ledger`, `ChainRun.restartCode`. No test assigns a `ChainRun` field.
- Direct `ChainRun(` builds: `run_chain_test.dart` :507, :2989, :3088, :3209, :4276 and
  `agentctl_codegen_test.dart:190`.
- Importers of `run_chain_test.dart`: `agentctl_codegen_test` (`FakeGates`, `chainFixture`,
  `chainParts`, `defaultAgent`, `result`), `trusted_root_test` (`FakeGates`, `chainFixture`,
  `chainRun`, `defaultAgent`), `restack_test`, `tracking_test`, `publish_plan_test`
  (`chainFixture`).
- `orchestrator_units_test.dart` uses `Finding` (group 'findings' :1016), `reviewBatches`
  ('review batches' :1029), the titles and `ChainRun.tokenBudget` ('chain helpers' :1656),
  `inAnyPackage` (:1908).
- `test/core/di/run_scope_test.dart` calls `pushRunScope` on a bare `GetIt.asNewInstance()`
  without `configureDependencies` (why 07-01 enables multiple registrations there).
- `challengeFindings` (:1815) re-reads `f.challenged` on local lists after `_rule` mutates
  the same objects (:1847–1864): safe only while `Finding` is mutable (D30).
- `refactor_cases.dart`: case names are a multiset over every `*_test.dart`, file and group
  ignored, so moving a case keeps it; `testsToRun` follows `export`s inside `lib/` only.

### The container today

- `@InjectableInit()` in `lib/src/core/di/injection.dart`; registrations: git and GitHub
  repositories (factories), `FileStore`, `Clock`, `LockStore`, `ProcessControl` (lazy
  singletons), `SandboxLauncher` (factory). No `@module`.
- `run_scope.dart` pushes `'run'` by hand and registers `Workspace`, `Shell`, `InfraRetry`,
  `StatePaths?`, `Ledger?`. `entry.dart` builds `Repo`, `BoardRepository`, `ClaudeCli`,
  `RunShLauncher`, `SandboxedGates`, `StatusFile`, `RedactingGitHub` by hand.
- injectable 3.0.0 / injectable_generator 3.1.3 / get_it 9.2.1: `@Injectable(scope:)` and
  `@LazySingleton(scope:)` generate an `init<Scope>Scope()` extension;
  `allowMultipleRegistrations` (on `@InjectableInit`) skips the duplicate check; missing
  dependencies only warn (`throwOnMissingDependencies: false`); `getAll<T>()` needs
  `enableRegisteringMultipleInstancesOfOneType()`.
- `core/` may not import an area (`importIssues`), so chain registrations live in `chain/`.
- `constructedOnlyInData` exempts `core/di/`, `*/data/`, `lib/agentctl.dart`, `entry.dart`.

### Versions and layout

- `tool/agentctl` is `0.59.17` on this branch (`0.59.19` on `dev`); `lib/src/plan/` and
  `lib/src/reporting/` don't exist yet; `chain/` has only `domain/entities/` (config,
  budgets, ladder config, ledger rows, status record, usage).
- `tool/agentctl/AGENTS.md` was edited by an agent step before
  (`app_style_structure` 01-05).

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-entities/` | Entities, run context and state, the harness | tool/agentctl |
| 02 | `chains/02-run_services/` | Run support, commits, records, GitHub reporting, dependencies, gates | tool/agentctl |
| 03 | `chains/03-agents/` | Budget guard, agent launches, arbiter, ladder, lessons | tool/agentctl |
| 04 | `chains/04-phases/` | The Phase interface, the five phases, the step pipeline | tool/agentctl |
| 05 | `chains/05-review/` | Chain gate and the review pipeline | tool/agentctl |
| 06 | `chains/06-run_edges/` | Halt reporting, wrap-up, preflight, direct importers | tool/agentctl |
| 07 | `chains/07-composition/` | The run scope wires everything; ChainRun moves; run_chain.dart goes | tool/agentctl |

- [[specs/break_chain_runner/chains/01-entities/01-01-harness_and_titles|01-01]] Chain run harness and chain titles
- [[specs/break_chain_runner/chains/01-entities/01-02-review_json_pin|01-02]] Pin the review-state JSON
- [[specs/break_chain_runner/chains/01-entities/01-03-finding_freezed|01-03]] Finding freezed, review batches moved
- [[specs/break_chain_runner/chains/01-entities/01-04-review_state_freezed|01-04]] ReviewState freezed with a ReviewBook
- [[specs/break_chain_runner/chains/01-entities/01-05-ladder_result_paths|01-05]] LadderResult freezed, package paths moved
- [[specs/break_chain_runner/chains/01-entities/01-06-step_freezed|01-06]] Step freezed in the plan domain
- [[specs/break_chain_runner/chains/01-entities/01-07-run_context|01-07]] RunContext
- [[specs/break_chain_runner/chains/01-entities/01-08-run_state_access|01-08]] RunState, RunStateStore and RunAccess
- [[specs/break_chain_runner/chains/02-run_services/02-01-run_support|02-01]] RunSupport
- [[specs/break_chain_runner/chains/02-run_services/02-02-committer|02-02]] Committer
- [[specs/break_chain_runner/chains/02-run_services/02-03-run_records|02-03]] RunRecords
- [[specs/break_chain_runner/chains/02-run_services/02-04-github_reporter|02-04]] GitHubReporter
- [[specs/break_chain_runner/chains/02-run_services/02-05-dependencies|02-05]] Dependencies
- [[specs/break_chain_runner/chains/02-run_services/02-06-gate_runner|02-06]] GateRunner
- [[specs/break_chain_runner/chains/03-agents/03-01-budget_guard|03-01]] BudgetGuard
- [[specs/break_chain_runner/chains/03-agents/03-02-agent_launcher|03-02]] AgentLauncher
- [[specs/break_chain_runner/chains/03-agents/03-03-arbiter|03-03]] Arbiter
- [[specs/break_chain_runner/chains/03-agents/03-04-ladder|03-04]] Ladder
- [[specs/break_chain_runner/chains/03-agents/03-05-lessons|03-05]] Lessons
- [[specs/break_chain_runner/chains/04-phases/04-01-phase_interface|04-01]] The Phase interface and step scope helpers
- [[specs/break_chain_runner/chains/04-phases/04-02-red_phase|04-02]] RedPhase
- [[specs/break_chain_runner/chains/04-phases/04-03-green_phase|04-03]] GreenPhase
- [[specs/break_chain_runner/chains/04-phases/04-04-snap_polish|04-04]] SnapPhase and PolishPhase
- [[specs/break_chain_runner/chains/04-phases/04-05-check_phase|04-05]] CheckPhase
- [[specs/break_chain_runner/chains/04-phases/04-06-step_pipeline|04-06]] StepPipeline
- [[specs/break_chain_runner/chains/05-review/05-01-chain_gate|05-01]] ChainGate
- [[specs/break_chain_runner/chains/05-review/05-02-skeptic|05-02]] ReviewDiffs and Skeptic
- [[specs/break_chain_runner/chains/05-review/05-03-review_poster|05-03]] ReviewPoster
- [[specs/break_chain_runner/chains/05-review/05-04-finding_fixer|05-04]] FindingFixer
- [[specs/break_chain_runner/chains/05-review/05-05-review_pipeline|05-05]] ReviewPipeline
- [[specs/break_chain_runner/chains/06-run_edges/06-01-halt_reporter|06-01]] HaltReporter
- [[specs/break_chain_runner/chains/06-run_edges/06-02-wrap_up|06-02]] WrapUp
- [[specs/break_chain_runner/chains/06-run_edges/06-03-preflight|06-03]] Preflight
- [[specs/break_chain_runner/chains/06-run_edges/06-04-importers_direct|06-04]] Title and review-state importers go direct
- [[specs/break_chain_runner/chains/07-composition/07-01-generated_run_scope|07-01]] The run scope from the generated init
- [[specs/break_chain_runner/chains/07-composition/07-02-chain_run_wired|07-02]] ChainRun resolvable from the run scope
- [[specs/break_chain_runner/chains/07-composition/07-03-resolved_from_scope|07-03]] entry.dart and the harness resolve ChainRun
- [[specs/break_chain_runner/chains/07-composition/07-04-phase_registration_pin|07-04]] Pin the phase registration
- [[specs/break_chain_runner/chains/07-composition/07-05-chain_run_moved|07-05]] ChainRun moves to the chain area
- [[specs/break_chain_runner/chains/07-composition/07-06-importers_repointed|07-06]] The last importers of run_chain.dart repointed
- [[specs/break_chain_runner/chains/07-composition/07-07-run_chain_deleted|07-07]] run_chain.dart deleted
