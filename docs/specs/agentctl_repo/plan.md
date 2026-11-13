---
tags:
  - spec
topic: agentctl_repo
format: 4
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

- [[specs/agentctl_repo/notes/d1_flag|D1 — Flag]]
- [[specs/agentctl_repo/notes/d2_scope_split|D2 — Scope split]]
- [[specs/agentctl_repo/notes/d3_areas_and_names|D3 — Areas and names]]
- [[specs/agentctl_repo/notes/d4_either|D4 — Either]]
- [[specs/agentctl_repo/notes/d5_failure_cases|D5 — Failure cases]]
- [[specs/agentctl_repo/notes/d6_bridge|D6 — Bridge]]
- [[specs/agentctl_repo/notes/d7_moves|D7 — Moves]]
- [[specs/agentctl_repo/notes/d8_github_migration|D8 — GitHub migration]]
- [[specs/agentctl_repo/notes/d9_callers|D9 — Callers]]
- [[specs/agentctl_repo/notes/d10_gh_adapters|D10 — gh adapters]]
- [[specs/agentctl_repo/notes/d11_container|D11 — Container]]
- [[specs/agentctl_repo/notes/d12_clock|D12 — Clock]]
- [[specs/agentctl_repo/notes/d13_test_support|D13 — Test support]]
- [[specs/agentctl_repo/notes/d14_assertions|D14 — Assertions]]
- [[specs/agentctl_repo/notes/d15_process_seams|D15 — Process seams]]
- [[specs/agentctl_repo/notes/d16_composition_points|D16 — Composition points]]
- [[specs/agentctl_repo/notes/d17_git_reach|D17 — Git reach]]
- [[specs/agentctl_repo/notes/d18_verify|D18 — Verify]]
- [[specs/agentctl_repo/notes/d19_repo|D19 — Repo]]
- [[specs/agentctl_repo/notes/d20_launch_failure|D20 — Launch failure]]
- [[specs/agentctl_repo/notes/d21_dtos|D21 — DTOs]]
- [[specs/agentctl_repo/notes/d22_agent_entities|D22 — Agent entities]]
- [[specs/agentctl_repo/notes/d23_versions|D23 — Versions]]
- [[specs/agentctl_repo/notes/d24_out_of_scope|D24 — Out of scope]]
- [[specs/agentctl_repo/notes/d25_property_tests|D25 — Property tests]]
- [[specs/agentctl_repo/notes/d26_coverage|D26 — Coverage]]
- [[specs/agentctl_repo/notes/d27_line_cap|D27 — Line cap]]
- [[specs/agentctl_repo/notes/d28_test_layout|D28 — Test layout]]
- [[specs/agentctl_repo/notes/d29_gate_time|D29 — Gate time]]
- [[specs/agentctl_repo/notes/d30_construction_rule|D30 — Construction rule]]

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
