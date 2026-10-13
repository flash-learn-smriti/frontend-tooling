---
tags:
  - spec
topic: agentctl_repo
format: 2
---
# Agentctl repo — plan

Requirement: [[specs/agentctl_repo/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (this is its feature `agentctl_data_layer`, its filesystem and
state-DTO half split off, D2). Builds on [[specs/app_style_structure/plan|app style structure]]
(the area layout, `Failure`, the composition root and the line cap, on `dev` since #275) and
[[specs/edit_agentctl/notes/self_hosting|self hosting]].

Every chain is an agent chain on `tool/agentctl` under `self_hosting: true`; there is no human
chain. Terms: [[specs/agentctl_repo/notes/failure_bridge|failure bridge]],
[[specs/agentctl_repo/notes/run_scope|run scope]],
[[specs/agentctl_repo/notes/additive_migration|additive migration]],
[[specs/agentctl_repo/notes/test_support|test support]],
[[specs/agentctl_repo/notes/refactor_verify|refactor verify]]. Interfaces:
[[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]],
[[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]],
[[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]],
[[specs/agentctl_repo/notes/agent_runner|AgentRunner]],
[[specs/agentctl_repo/notes/process_control|ProcessControl]],
[[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]],
[[specs/agentctl_repo/notes/clock|Clock]].
Entities and components: [[specs/agentctl_repo/notes/fake_git_hub|FakeGitHub]], [[specs/agentctl_repo/notes/function_clock|FunctionClock]], [[specs/agentctl_repo/notes/agent_outcome|AgentOutcome]], [[specs/agentctl_repo/notes/board_config|BoardConfig]], [[specs/agentctl_repo/notes/board_repository|BoardRepository]], [[specs/agentctl_repo/notes/chain_run|ChainRun]], [[specs/agentctl_repo/notes/claude_cli|ClaudeCli]], [[specs/agentctl_repo/notes/fake_board|FakeBoard]], [[specs/agentctl_repo/notes/fake_clock|FakeClock]], [[specs/agentctl_repo/notes/fake_runner|FakeRunner]], [[specs/agentctl_repo/notes/gate_error|GateError]], [[specs/agentctl_repo/notes/gh_board|GhBoard]], [[specs/agentctl_repo/notes/gh_cli|GhCli]], [[specs/agentctl_repo/notes/git_hub|GitHub]], [[specs/agentctl_repo/notes/git_hub_issues|GitHubIssues]], [[specs/agentctl_repo/notes/git_hub_repository|GitHubRepository]], [[specs/agentctl_repo/notes/git_repository|GitRepository]], [[specs/agentctl_repo/notes/infra_failure|InfraFailure]], [[specs/agentctl_repo/notes/infra_retry|InfraRetry]], [[specs/agentctl_repo/notes/io_process_control|IoProcessControl]], [[specs/agentctl_repo/notes/io_shell|IoShell]], [[specs/agentctl_repo/notes/recording_shell|RecordingShell]], [[specs/agentctl_repo/notes/state_paths|StatePaths]], [[specs/agentctl_repo/notes/status_file|StatusFile]], [[specs/agentctl_repo/notes/stream_parser|StreamParser]].

> [!note] Gate time: `step_gate_minutes` is 40 on `dev` (68a1435e)
> `test/run_chain_test.dart` alone takes about 13 minutes, and the check gate of most steps
> runs it (it imports most of the files this feature edits); 15 minutes would kill it. The run
> reads `tool/agentctl/config.yaml` from the trusted root (the merge-base with `dev`), so the
> raise landed on `dev` first and this branch merged it (D29).

## Decisions

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Flag | `self_hosting: true` added to requirements.md by the planner (the feature was started without `SELF_HOSTING=1`); `publish-plan` commits it. (user: no objection) |
| D2 | Scope split | This feature: git, `gh`, the board, claude, the gate sandbox, process control, the clock, `Either` at their domain interfaces, the container. Out, to a follow-up feature `agentctl_files_and_dtos` (~30 steps): every `File`/`Directory`/`FileSystemEntity` site behind a filesystem interface, and freezed DTOs for ledger rows (a sealed union, one case per kind, all 19, `toJson` in today's key order with `ts` first), state files and `config.yaml` (`config.dart` off the allowlist). (user) |
| D3 | Areas and names | `workspace`: git, `Shell`, `Clock`, `ProcessControl`; `github`: gh, board, entities, DTOs; `agents`: claude; `gates`: the sandbox launcher. App naming: `XRepositoryInterface` in `domain/repositories/`, `XRepository` in `data/repositories/`. (user: no objection) |
| D4 | Either | The domain interfaces return `Either<Failure, T>`: git, GitHub, board, `AgentRunner`, `ProcessControl.userId`; every legacy caller folds with `orThrow()`. (user) |
| D5 | Failure cases | `Failure.gate(text, {isTransient})` and `Failure.infra(what, lastError)` carry today's exact `GateError` and `InfraFailure` texts, so no message changes. *(planner)* |
| D6 | Bridge | `orThrow()` on `Either` and `Future<Either>`, and `fromThrown`, in `core/failure_bridge.dart`; `InfraRetry.runEither` retries a transient `Left` with today's delays. *(planner)* |
| D7 | Moves | A moved type stays importable from its old file through an `export`; a temporary default construction is allowed until the step that ends its migration; at most three lib files per step. *(planner)* |
| D8 | GitHub migration | Call sites are folded first with a transitional passthrough `orThrow` (in `core/failure_bridge.dart`), the logic moves into native adapters, then the interfaces flip. The passthrough lives in `core/failure_bridge.dart` with the real `orThrow`, so a folded file imports one library either way (plan-critic); `GitHub` and `Board` stay as typedefs of the new interfaces (`ponytail:`) until `agentctl_commands` moves their users. Dart's extension resolution was checked while planning. *(planner)* |
| D9 | Callers | Every caller migrates in this feature, `run_chain.dart` included; the throwing `GitHub` and `Board` interfaces are deleted. (user) |
| D10 | gh adapters | `GhCli` splits into `GitHubIssues` and `GitHubRepository` (each under 400 lines), `GhBoard` becomes `BoardRepository`; `RedactingGitHub` decorates the new interface; `GhCli`/`GhBoard` survive as constructor shims until 07-08. The adapters take a `Workspace` (not a shell and a path), so the container can build `GitHubRepository`; `BoardRepository` is built by the entry points, since each command loads its own board config. *(planner, plan-critic)* |
| D11 | Container | Adapters register by annotation; a run scope (`pushRunScope`) holds `Workspace`, `Shell`, a lazily built `InfraRetry`, `StatePaths` and the `Ledger`; `lib/agentctl.dart` `run` and `entry.dart` `_runChain` configure, push, resolve and pop. *(planner)* |
| D12 | Clock | Our own `Clock` (`now`, `sleep`), no `package:clock`. It replaces time in `ChainRun`, `InfraRetry`, `StatusFile`, `Supervisor`/`IoProcessControl` and `ClaudeCli`; the other `DateTime.now()` calls (ledger, state files, locks, tracking, feature, deps, `agentctl.dart`, `entry.dart`'s status callback) go with the follow-up feature. Timers stay real. Test helpers that took `now`/`sleep` functions build a `FunctionClock` from them (`test/support/`), keeping each test's time semantics. *(planner, plan-critic)* |
| D13 | Test support | `test/support/`: the stateful fakes move there as `extends Fake implements …` with their recording API, plus `mocks.dart` with one `Mock` per new interface. (user) |
| D14 | Assertions | No matcher changes, only setup and imports; where the object under test is built inside an `expect(...)` (`board_test`, `estimates_test`, `self_hosting_paths_test`) or a value call needs `.orThrow()`, the receiver may change and the matcher may not; `github_cli_test.dart` and `board_test.dart` drive the new adapters through test-only throwing wrappers. *(planner)* |
| D15 | Process seams | `Shell` keeps `ProcResult` (a non-zero exit is data) (user); `SandboxLauncher` likewise; `ProcessControl` sits below `Shell` and uses `dart:io` directly. *(planner)* |
| D16 | Composition points | `lib/agentctl.dart` and `lib/src/orchestrator/entry.dart` may construct; stateless system adapters (`SystemClock`, `IoProcessControl`) may be `const` default parameters of legacy classes until `agentctl_commands`. *(planner)* |
| D17 | Git reach | `out` and `run` are the raw escape hatch (`ponytail:`); the raw `ws.git` calls in `gate_cache`, `spec`, `trusted_root`, `native_assets`, `deps`, `docs_check`, `entry` and `Workspace.discover` stay, for `agentctl_commands`. *(planner)* |
| D18 | Verify | A refactor step's `verify:` is `dart analyze --fatal-infos` plus up to five small direct test importers; check runs the rest; `run_chain_test.dart` is never in `verify:`. *(planner)* |
| D19 | Repo | `Repo` stays a throwing policy class (`commit`, scope, drift, secrets, `protectedChanges`) with `gitRepository` injected; `Halt` is untouched; the `Git` class is deleted in 03-10. *(planner)* |
| D20 | Launch failure | `ClaudeCli` returns `Left(Failure.process(executable, 127, message))` when `Process.start` throws (a missing worktree directory; a missing executable is not one: `setsid` starts and exits 127, a `crash` outcome as today); the chain run halts that unit with the `GateError` text (exit 1) where it used to report a crash. The one deliberate output change. *(planner)* |
| D21 | DTOs | gh and claude-stream DTOs only parse; nothing is written back, so key order is moot here. *(planner)* |
| D22 | Agent entities | `AgentOutcome` becomes freezed; `AgentSpec` keeps its hand-written `copyWith`, `resumed` and `args()`. *(planner)* |
| D23 | Versions | `tool/agentctl` 0.33.2 → 0.34.0 (01-01), 0.35.0 (02-01), 0.36.0 (03-01), 0.37.0 (04-01), 0.38.0 (05-01), 0.39.0 (06-01), 0.40.0 (07-01): one minor per chain. *(planner)* |
| D24 | Out of scope | `Platform.environment` (`agentctl_commands`); `ReviewState`, `Finding`, run state (`agentctl_chain_run_split`); `CommandRunner`; docs. *(planner)* |
| D25 | Property tests | None: `fuzz_support` depends on Flutter; pure functions get example cases (app_style_structure D20). *(planner)* |
| D26 | Coverage | The chain gate's diff coverage doesn't measure agentctl; ≥ 90 % holds by every new branch having a named case (app_style_structure D21). *(planner)* |
| D27 | Line cap | A step that may shrink an allowlisted file lists `core/layout/line_cap.dart` and drops the entry when the file ends at ≤ 400 lines: `repo.dart` (02-06), `github.dart` (05-02 or 05-03), `claude.dart` (06-02). 07-11 pins all three off. *(planner)* |
| D28 | Test layout | New tests mirror `lib/src/` under `test/`. *(planner)* |
| D29 | Gate time | `step_gate_minutes` raised from 15 to 40 on `dev` (68a1435e, agentctl 0.33.2) before chain 01, and merged into this branch. (user) |
| D30 | Construction rule | `constructionIssues` reports `Repo(`, `Git(`, `GhCli(`, `GhBoard(`, `ClaudeCli(`, `IoShell(`, `GitRepository(`, `GitHubRepository(`, `BoardRepository(`, `RunShLauncher(` outside `core/di/`, `*/data/`, the two entry points, generated files and a class's own declaration (A8). *(planner)* |

## Facts found while planning

### Seams that already existed

- `Shell` (interface) and `IoShell` in `lib/src/shell.dart`; `IoShell` maps a `ProcessException`
  to exit 127 and a timeout to 124 with the stderr replaced. Built only in `lib/agentctl.dart`
  (`run`) and `entry.dart` (`_runChain`).
- `GitHub` (27 methods, `orchestrator/github.dart`) and `Board` (`orchestrator/board.dart`) are
  `abstract interface class`es; `GhCli`, `RedactingGitHub` (`orchestrator/secrets.dart`) and
  `FakeGitHub` implement `GitHub`; `GhBoard` and `FakeBoard` implement `Board`.
- `AgentRunner` (`orchestrator/claude.dart`) with `ClaudeCli` and the test-only `FakeRunner`
  (`test/run_chain_test.dart`); `Gates` with `SandboxedGates` (`orchestrator/gate_runner.dart`).
- No interface for git: `Git` (`lib/src/git.dart`) and `Repo` (`orchestrator/repo.dart`) are
  concrete. `Repo` builds `Git(ws)` and `Templates`, defaults its retry to `InfraRetry()`, and
  is constructed in `feature.dart` (six times), `stack.dart`, `milestones.dart`, `tracking.dart`
  (`ghSync`), `entry.dart` and inside `ChainRun`.
- `ChainRun` builds its own `InfraRetry`, `Repo` and a second `Ledger` on the same file as
  `entry.dart`'s; its `sleep`/`now` default to `Future.delayed`/`DateTime.now`.

### Process calls outside `Shell`

`supervisor.dart` (`killGroup`, `_groupAlive`: `bash -c kill`), `status.dart` (`processAlive`:
`kill -0`, synchronous), `agent_settings.dart` (`probeNestedUserns`: `bwrap`), `entry.dart`
(`sandboxLayout`: `id -u`), `claude.dart` (`ClaudeCli.run`: `Process.start('setsid', …)`). The
gate sandbox command line `bash <run.sh> …` is built in `SandboxedGates.run`, `agentctlCodegen`
and `requireGateSandbox`.

### Callers that hand `GitHub` around

`run_chain.dart` (17 calls), `feature.dart` (14), `tracking.dart` (19), `stack.dart` (10),
`milestones.dart` (9), `lifecycle.dart` (3); board calls in the same files. Functions taking a
`GitHub` call each other across these files (`linkPr`, `setCard`, `syncChain`, `restack`,
`finishStack`, `createChainIssue`, …), and `feature.dart`/`tracking.dart` call each other, so
no single parameter type can change one file at a time: hence D8.

### Git callers

`repo.git.*` in `run_chain.dart` (27), `feature.dart` (14), `stack.dart` (6) and one each in
`tracking`, `estimates`, `halt_memory`, `milestones`; `ctx.git.*` in `green`, `red`, `snap`,
`polish`, `orchestrator_gates`; `Git(ws)` built in `step_context.dart`, `diff_coverage.dart`,
`orchestrator_gates.dart` (`snapshotAt`, `workspaceGate`, `quick`) and `spec_docs.dart`
(`newSpec`, `progress`). `StepContext.load` is called only from `lib/agentctl.dart`.

### The refactor gate (as it runs on this branch's trusted root)

- Green runs no tests for `tdd: refactor`; check compares the multiset of case names over every
  `.dart` file under `test/` at the step's base with the working tree (`lost_cases` halts), and
  the package's total assertion count (`expect`, `verify`, `check`, …; `weakened_tests` halts).
- Check runs changed test files plus tests importing a changed lib file directly (through
  `export`s only).
- `tdd: none` may delete tests (07-09 deletes `legacy_or_throw_test.dart` with the passthrough).
- `test/run_chain_test.dart` ran in 12 m 56 s on the dev machine while planning; the full suite
  is documented at about 9 minutes and is run once per chain gate.

### Toolkit

- `fpdart`, `get_it`, `injectable`, `freezed`, `json_serializable`, `mocktail` are already
  dependencies (app_style_structure); nothing in `lib/` outside `core/` uses them yet, and the
  generated container config registers nothing.
- Short exemplars: `test/core/failure_test.dart`, `test/core/di/injection_test.dart`,
  `test/repo_retry_test.dart` (fake sleep and clock, `RecordingShell`),
  `test/self_hosting_test.dart` (`Fixture`, real git), `test/lock_test.dart` (subprocesses),
  `test/probe_context_test.dart`, `test/core/layout/line_cap_test.dart`.

## Follow-up feature

`agentctl_files_and_dtos`, P0, 25–35 steps, after this one and before
`agentctl_chain_run_split`: in [[orchestrator_v5]] since a09b0706, which also rescheduled the
milestone from 2026-10-08 (due 2026-11-11). Every `File`/`Directory`/`FileSystemEntity` site
behind a `FileStore` interface, the remaining `DateTime.now()` calls onto `Clock`, and freezed
DTOs for ledger rows (D2), `InProgress`, `HaltRecord`, the status and lock files and
`config.yaml` (`config.dart` off the allowlist).

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-core_seams/` | Failure cases, `orThrow`, `runEither`, `Clock`, run scope, `Shell` move, `ProcessControl` | tool/agentctl |
| 02 | `chains/02-git_adapter/` | The git repository interface and adapter; `Git` and `Repo` delegate | tool/agentctl |
| 03 | `chains/03-git_callers/` | Every git caller on the interface; the `Git` class deleted | tool/agentctl |
| 04 | `chains/04-github_calls/` | GitHub entities and DTOs, the `Either` interfaces, every gh call site folded | tool/agentctl |
| 05 | `chains/05-github_adapters/` | `ghCommand`, the gh and board adapters, the interfaces flip | tool/agentctl |
| 06 | `chains/06-agents/` | Stream event DTOs, `StreamParser`, `AgentRunner` as `Either`, `ClaudeCli` in `agents/` | tool/agentctl |
| 07 | `chains/07-composition/` | `SandboxLauncher`, clock in the run, injection, resolution, shims gone, construction rule | tool/agentctl |

- [[specs/agentctl_repo/chains/01-core_seams/01-01-failure_cases|01-01]] Failure gate and infra cases
- [[specs/agentctl_repo/chains/01-core_seams/01-02-or_throw|01-02]] orThrow and fromThrown
- [[specs/agentctl_repo/chains/01-core_seams/01-03-run_either|01-03]] InfraRetry.runEither
- [[specs/agentctl_repo/chains/01-core_seams/01-04-clock|01-04]] Clock and SystemClock
- [[specs/agentctl_repo/chains/01-core_seams/01-05-run_scope|01-05]] Run scope
- [[specs/agentctl_repo/chains/01-core_seams/01-06-shell_move|01-06]] Shell into the workspace area
- [[specs/agentctl_repo/chains/01-core_seams/01-07-process_control|01-07]] ProcessControl
- [[specs/agentctl_repo/chains/01-core_seams/01-08-supervisor_control|01-08]] Supervisor and IoShell kill through ProcessControl
- [[specs/agentctl_repo/chains/01-core_seams/01-09-status_control|01-09]] Process liveness through ProcessControl
- [[specs/agentctl_repo/chains/01-core_seams/01-10-sandbox_probes|01-10]] Sandbox probes through ProcessControl
- [[specs/agentctl_repo/chains/02-git_adapter/02-01-git_entities|02-01]] Git entities into the workspace domain
- [[specs/agentctl_repo/chains/02-git_adapter/02-02-git_refs|02-02]] Git repository: refs and status
- [[specs/agentctl_repo/chains/02-git_adapter/02-03-git_changes|02-03]] Git repository: changes and added lines
- [[specs/agentctl_repo/chains/02-git_adapter/02-04-git_history|02-04]] Git repository: history and merges
- [[specs/agentctl_repo/chains/02-git_adapter/02-05-git_remote|02-05]] Git repository: fetch and push
- [[specs/agentctl_repo/chains/02-git_adapter/02-06-git_delegates|02-06]] Git and Repo delegate to the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-01-run_chain_git|03-01]] ChainRun runs git through the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-02-feature_git|03-02]] Feature lifecycle runs git through the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-03-stack_git|03-03]] Restack and feature-run on the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-04-tracking_git|03-04]] Milestones and tracking on the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-05-estimates_git|03-05]] Estimates and halt memory on the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-06-step_context_git|03-06]] StepContext gets the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-07-gates_git|03-07]] Red, green and snap on the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-08-check_git|03-08]] Check, quick and the chain gate on the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-09-polish_spec_git|03-09]] Polish and spec docs on the git repository
- [[specs/agentctl_repo/chains/03-git_callers/03-10-git_wrapper_gone|03-10]] Delete the Git wrapper
- [[specs/agentctl_repo/chains/04-github_calls/04-01-github_entities|04-01]] GitHub entities freezed
- [[specs/agentctl_repo/chains/04-github_calls/04-02-github_dtos|04-02]] GitHub DTOs
- [[specs/agentctl_repo/chains/04-github_calls/04-03-github_interfaces|04-03]] GitHub and board Either interfaces
- [[specs/agentctl_repo/chains/04-github_calls/04-04-fold_run_chain|04-04]] Fold the chain run's GitHub calls
- [[specs/agentctl_repo/chains/04-github_calls/04-05-fold_feature|04-05]] Fold the feature lifecycle's GitHub calls
- [[specs/agentctl_repo/chains/04-github_calls/04-06-fold_tracking|04-06]] Fold tracking, stack and milestone GitHub calls
- [[specs/agentctl_repo/chains/05-github_adapters/05-01-gh_command|05-01]] ghCommand
- [[specs/agentctl_repo/chains/05-github_adapters/05-02-github_issues|05-02]] GitHubIssues adapter
- [[specs/agentctl_repo/chains/05-github_adapters/05-03-github_repository|05-03]] GitHubRepository adapter
- [[specs/agentctl_repo/chains/05-github_adapters/05-04-board_repository|05-04]] BoardRepository adapter
- [[specs/agentctl_repo/chains/05-github_adapters/05-05-github_flip|05-05]] GitHub flips to the Either interface
- [[specs/agentctl_repo/chains/05-github_adapters/05-06-board_flip|05-06]] Board flips to the Either interface
- [[specs/agentctl_repo/chains/06-agents/06-01-stream_event|06-01]] Claude stream event DTOs
- [[specs/agentctl_repo/chains/06-agents/06-02-stream_parser|06-02]] StreamParser on stream events
- [[specs/agentctl_repo/chains/06-agents/06-03-agent_entities|06-03]] Agent entities into the agents domain
- [[specs/agentctl_repo/chains/06-agents/06-04-probe_runner|06-04]] probe-context gets its runner
- [[specs/agentctl_repo/chains/06-agents/06-05-runner_either|06-05]] AgentRunner returns Either
- [[specs/agentctl_repo/chains/06-agents/06-06-claude_cli_move|06-06]] AgentRunner and ClaudeCli into the agents area
- [[specs/agentctl_repo/chains/06-agents/06-07-claude_cli_seams|06-07]] ClaudeCli gets a Clock and ProcessControl
- [[specs/agentctl_repo/chains/07-composition/07-01-sandbox_launcher|07-01]] SandboxLauncher
- [[specs/agentctl_repo/chains/07-composition/07-02-gates_sandbox|07-02]] Gates and the sandbox check on SandboxLauncher
- [[specs/agentctl_repo/chains/07-composition/07-03-codegen_sandbox|07-03]] agentctl codegen on SandboxLauncher
- [[specs/agentctl_repo/chains/07-composition/07-04-clock_chain|07-04]] ChainRun on Clock
- [[specs/agentctl_repo/chains/07-composition/07-05-chain_injection|07-05]] ChainRun gets Repo, Ledger and InfraRetry injected
- [[specs/agentctl_repo/chains/07-composition/07-06-clock_infra|07-06]] InfraRetry and StatusFile on Clock
- [[specs/agentctl_repo/chains/07-composition/07-07-resolve_adapters|07-07]] Entry points resolve the GitHub adapter
- [[specs/agentctl_repo/chains/07-composition/07-08-shims_gone|07-08]] Delete the GhCli and GhBoard shims and the killGroup forwarder
- [[specs/agentctl_repo/chains/07-composition/07-09-legacy_or_throw_gone|07-09]] Delete the transitional orThrow
- [[specs/agentctl_repo/chains/07-composition/07-10-construction_rule|07-10]] Construction rule
- [[specs/agentctl_repo/chains/07-composition/07-11-structure_rule|07-11]] Structure test applies the construction rule
