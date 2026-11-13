---
tags:
  - spec
topic: agentctl_commands
format: 4
---
# Agentctl commands — plan

Requirement: [[specs/agentctl_commands/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (its feature `agentctl_commands`, cut in two: D2). Builds on
[[specs/break_chain_runner/plan|break_chain_runner]] (the `chain/` area, the run scope,
`allowMultipleRegistrations`) and [[specs/agentctl_repo/plan|agentctl_repo]] (the container,
`Failure`, the construction rule).

Every chain is an agent chain on `tool/agentctl` under `self_hosting: true`; there is no human
chain. Steps are `tdd: refactor` except the characterize pins (01-02 … 01-05, 08-07,
09-05), three strict seams (01-01, 07-01, 09-01) and the final deletion (09-07, `none`).

> [!note] Prerequisite, done
> The `check` gate accepts import-only edits outside `files:` in a `tdd: refactor` step
> ([[specs/agentctl_commands/notes/import_only_edits|import-only edits]]), merged into `dev`
> from `chore-import_only_edits` and from `dev` into `feat-agentctl_commands`. Without it 03-01,
> 03-05, 04-06 and most splits would exceed three files.

- How code moves: [[specs/agentctl_commands/notes/move_rules|move rules]],
  [[specs/agentctl_commands/notes/split_map|split map]],
  [[specs/agentctl_commands/notes/refactor_verify|refactor verify]].
- The CLI: [[specs/agentctl_commands/notes/cli_contract|CLI contract]],
  [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]],
  [[specs/agentctl_commands/notes/gate_command|GateCommand]],
  [[specs/agentctl_commands/notes/agentctl_runner|AgentctlRunner]],
  [[specs/agentctl_commands/notes/commands|commands]],
  [[specs/agentctl_commands/notes/command_move|command move]].
- Types: [[specs/agentctl_commands/notes/gate_result|GateResult]],
  [[specs/agentctl_commands/notes/gate_call|GateCall]],
  [[specs/agentctl_commands/notes/config_files|ConfigFiles]].
- Existing types the steps name, unchanged here:
  [[specs/agentctl_commands/notes/gate_outcome|GateOutcome]],
  [[specs/agentctl_commands/notes/gate_error|GateError]],
  [[specs/agentctl_commands/notes/restart_needed|RestartNeeded]],
  [[specs/agentctl_commands/notes/config_repository|ConfigRepository]],
  [[specs/agentctl_commands/notes/config_repository_interface|ConfigRepositoryInterface]],
  [[specs/agentctl_commands/notes/repo_for|RepoFor]].

## Decisions

- [[specs/agentctl_commands/notes/d1_flag|D1 — Flag]]
- [[specs/agentctl_commands/notes/d2_scope|D2 — Scope]]
- [[specs/agentctl_commands/notes/d3_import_only_edits|D3 — Import-only edits]]
- [[specs/agentctl_commands/notes/d4_bad_flags|D4 — Bad flags]]
- [[specs/agentctl_commands/notes/d5_feature_area|D5 — Feature area]]
- [[specs/agentctl_commands/notes/d6_gates_stay_sandboxed|D6 — Gates stay sandboxed]]
- [[specs/agentctl_commands/notes/d7_gateresult|D7 — GateResult]]
- [[specs/agentctl_commands/notes/d8_pins_first|D8 — Pins first]]
- [[specs/agentctl_commands/notes/d9_usage|D9 — Usage]]
- [[specs/agentctl_commands/notes/d10_versions|D10 — Versions]]
- [[specs/agentctl_commands/notes/d11_cli_base|D11 — CLI base]]
- [[specs/agentctl_commands/notes/d12_commands|D12 — Commands]]
- [[specs/agentctl_commands/notes/d13_registrations|D13 — Registrations]]
- [[specs/agentctl_commands/notes/d14_routing|D14 — Routing]]
- [[specs/agentctl_commands/notes/d15_command_homes|D15 — Command homes]]
- [[specs/agentctl_commands/notes/d16_split_map|D16 — Split map]]
- [[specs/agentctl_commands/notes/d17_configfiles|D17 — ConfigFiles]]
- [[specs/agentctl_commands/notes/d18_required_parameters|D18 — Required parameters]]
- [[specs/agentctl_commands/notes/d19_entry_dart|D19 — entry.dart]]
- [[specs/agentctl_commands/notes/d20_line_cap|D20 — Line cap]]
- [[specs/agentctl_commands/notes/d21_verify|D21 — Verify]]
- [[specs/agentctl_commands/notes/d22_codegen|D22 — Codegen]]
- [[specs/agentctl_commands/notes/d23_move_rules|D23 — Move rules]]
- [[specs/agentctl_commands/notes/d24_gatecall_sites|D24 — GateCall sites]]
- [[specs/agentctl_commands/notes/d25_out_of_scope|D25 — Out of scope]]
- [[specs/agentctl_commands/notes/d26_property_tests|D26 — Property tests]]
- [[specs/agentctl_commands/notes/d27_coverage|D27 — Coverage]]
- [[specs/agentctl_commands/notes/d28_package_guide|D28 — Package guide]]
- [[specs/agentctl_commands/notes/d29_before_setup|D29 — Before setup]]
- [[specs/agentctl_commands/notes/d30_command_pin|D30 — Command pin]]

## Facts found while planning

### The dispatcher today

- `lib/agentctl.dart`: `run(argv)` :110; the hand-rolled parse :111–136 (flags anywhere,
  values only as `--x=v`, unknown flags ignored); setup :138–179 (`Workspace.discover`,
  `configureDependencies`, `topicRoot` for `_topicCommands`, `ConfigRepository`, lazy strict
  `InfraRetry`, `pushRunScope` with the lenient one); the 31-case `switch` :180–490; the
  shared tail :491–495; `RestartNeeded` → 75 :496, `GateError` → JSON exit 2 :499; `usage`
  :61–108; `_topicCommands` :511, `_lockTopic` :521, `_int` :524.
- No test calls `run(argv)`. `test/gen_entry_test.dart` (78 lines) runs `bin/gen.dart` through
  `Process.run(Platform.resolvedExecutable, ['run', …])`, the harness the CLI pins copy.
- `args: ^2.7.0` is already a dependency and unused.
- Every gate verdict is a subprocess: `SandboxedGates.run` (`orchestrator/gate_runner.dart:125`)
  runs `[paths.agentctlBin, …args]` through `RunShLauncher`, taking the last stdout line that
  starts with `{`. Under self hosting the binary is compiled from the trusted root
  (`entry.dart:266`).
- Gate argv today: `red_phase.dart:52`, `green_phase.dart:81` and `:188` (via
  `ladder.climb(gate:)`); `snap_phase.dart:50`, `polish_phase.dart:58` and `:65`,
  `check_phase.dart:75`, `arbiter.dart:105` (via `gateRunner.runGate`); `chain_gate.dart:58`,
  `:77` (bench) and `:171` (quick); `review_pipeline.dart:97`; `finding_fixer.dart:87`.

### The oversized files

- `orchestrator_gates.dart`: check :68–222 with helpers to :419; chain gate :421–630; quick
  :632–756. `ConfigRepository(` at :145 (the `--config` path or the workspace's).
- `briefs.dart`: `ConfigRepository(` fallback for `lessonsMax` at :331; `stepContext` callers
  pass `budgets` everywhere except `briefTokens` (:358), `testWriterBriefTokens` (:381) and
  `probe_context.dart:140`. `test/gen_entry_test.dart:47` reads `briefs.dart`'s source.
- `plan_check.dart`: `planIssues(ws, plan, {Budgets? budgets, ConfigRepository? config})` :18
  with `config ??= planConfig(ws)` :33; `sizeIssues` gets `budgets ?? config.budgets()` :46;
  callers `preflight.dart:87` (budgets only), `feature.dart:354` (neither), `planCheck` :498.
- `entry.dart`: `commonEnv` :397, imported by `chain/presentation/run/committer.dart:8` (the
  cycle entry → chain_run → committer → entry); `sandboxLayout` :301 with
  `const IoProcessControl(SystemClock())`; `writeSettings` :339 with `const IoFileStore()`;
  `loadRunConfig` :370 constructs `ConfigRepository`.
- `feature.dart`: cycles `feature → repo → secrets → feature` (`envDir`, `tlsDir`,
  `secrets.dart:13`) and `feature ↔ tracking` (`RepoFor`, `createChainIssue`,
  `tracking.dart:17`); `publishPlan` :340 has `Clock clock = const SystemClock()` (its caller
  already passes `clock`).

### Rules and gates

- `lineCapAllowlist` (`core/layout/line_cap.dart:5`) holds the six files; a stale entry fails
  `test/structure_test.dart`; `test/core/layout/line_cap_test.dart` has three allowlist cases.
- `importIssues` checks only area and core files and follows no exports; legacy files are
  free to import anything. A `tool/agentctl` step's `files:` counts every non-test file,
  barrel and `AGENTS.md` included (`_handWritten`, `orchestrator_gates.dart:366`).
- `tdd: none` may only delete test files (`commands/green.dart:23`); `tdd: refactor` may edit
  them but keeps every case name and the assertion total.
- `polishVerify` writes into its result (`polish.dart:253–257`); no other `GateResult` writer.
- `configureDependencies` already sets `allowMultipleRegistrations: true`, and the generated
  `init()` enables several registrations of one type. get_it 9.2.1's `getAll<T>()` reads only
  the current scope and throws when it is empty; `fromAllScopes: true` reads all (07-02).
- `writeReport` writes `toJson()` without `report`, so the report file has no `report` key
  (`result.dart:50`).

### Versions and layout

- `tool/agentctl` is `0.66.1` on `dev` after the import-only chore (`chore-import_only_edits`).
- `lib/src/reporting/` and `lib/src/feature/` don't exist yet; `core/` has `di/`, `layout/`,
  `failure.dart`, `failure_bridge.dart`.

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-pins_and_seams/` | Config seam, CLI pins, GateResult pinned and freezed | tool/agentctl |
| 02 | `chains/02-gate_split/` | `orchestrator_gates.dart` into `gates/` | tool/agentctl |
| 03 | `chains/03-briefs_split/` | `briefs.dart` into `plan/domain` and `agents/domain` | tool/agentctl |
| 04 | `chains/04-plan_check_split/` | `plan_check.dart` into `plan/` | tool/agentctl |
| 05 | `chains/05-entry_split/` | `entry.dart` down to the run-chain composition | tool/agentctl |
| 06 | `chains/06-feature_split/` | `feature.dart` into the new `feature` area | tool/agentctl |
| 07 | `chains/07-cli_runner/` | The runner, routing and the first 15 commands | tool/agentctl |
| 08 | `chains/08-commands/` | The other 16 commands; the `switch` goes; the commands pinned | tool/agentctl |
| 09 | `chains/09-gate_call/` | `GateCall` at every call site; the allowlist goes | tool/agentctl |

- [[specs/agentctl_commands/chains/01-pins_and_seams/01-01-config_files|01-01]] ConfigFiles
- [[specs/agentctl_commands/chains/01-pins_and_seams/01-02-dispatch_pins|01-02]] Pin the dispatch errors
- [[specs/agentctl_commands/chains/01-pins_and_seams/01-03-gate_output_pins|01-03]] Pin the gate output
- [[specs/agentctl_commands/chains/01-pins_and_seams/01-04-gate_result_pins|01-04]] Pin GateResult's JSON
- [[specs/agentctl_commands/chains/01-pins_and_seams/01-05-polish_keys_pin|01-05]] Pin polish-verify's key order
- [[specs/agentctl_commands/chains/01-pins_and_seams/01-06-gate_result_freezed|01-06]] GateResult freezed
- [[specs/agentctl_commands/chains/02-gate_split/02-01-snapshots_and_human_only|02-01]] Test snapshots and human-only failures
- [[specs/agentctl_commands/chains/02-gate_split/02-02-quick_gate|02-02]] The quick gate
- [[specs/agentctl_commands/chains/02-gate_split/02-03-refactor_verdict|02-03]] The refactor verdict; check reads config through ConfigFiles
- [[specs/agentctl_commands/chains/02-gate_split/02-04-workspace_gate|02-04]] The chain gate
- [[specs/agentctl_commands/chains/02-gate_split/02-05-check_gate|02-05]] The check gate; orchestrator_gates.dart deleted
- [[specs/agentctl_commands/chains/03-briefs_split/03-01-spec_text|03-01]] Spec text helpers
- [[specs/agentctl_commands/chains/03-briefs_split/03-02-brief_fragments|03-02]] Brief fragments
- [[specs/agentctl_commands/chains/03-briefs_split/03-03-budgets_required|03-03]] Briefs take budgets from the caller
- [[specs/agentctl_commands/chains/03-briefs_split/03-04-lessons_file|03-04]] Lessons file
- [[specs/agentctl_commands/chains/03-briefs_split/03-05-step_brief|03-05]] Step brief; briefs.dart deleted
- [[specs/agentctl_commands/chains/04-plan_check_split/04-01-config_passed_in|04-01]] Plan checks take their config
- [[specs/agentctl_commands/chains/04-plan_check_split/04-02-publish_plan_config|04-02]] publishPlan passes its config
- [[specs/agentctl_commands/chains/04-plan_check_split/04-03-identifier_rules|04-03]] Identifier rules
- [[specs/agentctl_commands/chains/04-plan_check_split/04-04-step_size_rules|04-04]] Step size rules
- [[specs/agentctl_commands/chains/04-plan_check_split/04-05-step_rules|04-05]] Step rules
- [[specs/agentctl_commands/chains/04-plan_check_split/04-06-plan_rules|04-06]] Plan rules and plan-check; plan_check.dart deleted
- [[specs/agentctl_commands/chains/05-entry_split/05-01-run_env|05-01]] commonEnv into the chain domain
- [[specs/agentctl_commands/chains/05-entry_split/05-02-host_tools|05-02]] Host tools
- [[specs/agentctl_commands/chains/05-entry_split/05-03-gate_tooling|05-03]] Gate tooling
- [[specs/agentctl_commands/chains/05-entry_split/05-04-sandbox_params|05-04]] Sandbox layout and settings take their adapters
- [[specs/agentctl_commands/chains/05-entry_split/05-05-agent_env|05-05]] Agent env
- [[specs/agentctl_commands/chains/05-entry_split/05-06-run_config|05-06]] Run config
- [[specs/agentctl_commands/chains/06-feature_split/06-01-local_env|06-01]] The feature area and local env
- [[specs/agentctl_commands/chains/06-feature_split/06-02-env_files_chain_issue|06-02]] Env files and chain issues
- [[specs/agentctl_commands/chains/06-feature_split/06-03-rollback|06-03]] Rollback
- [[specs/agentctl_commands/chains/06-feature_split/06-04-publish_plan|06-04]] Publish plan
- [[specs/agentctl_commands/chains/06-feature_split/06-05-feature_finish|06-05]] Feature finish
- [[specs/agentctl_commands/chains/06-feature_split/06-06-feature_start|06-06]] Feature start; feature.dart deleted
- [[specs/agentctl_commands/chains/07-cli_runner/07-01-runner|07-01]] AgentctlCommand, GateCommand, AgentctlRunner
- [[specs/agentctl_commands/chains/07-cli_runner/07-02-routing|07-02]] agentctl.dart routes to the runner
- [[specs/agentctl_commands/chains/07-cli_runner/07-03-red_green_snap|07-03]] red, green, snap
- [[specs/agentctl_commands/chains/07-cli_runner/07-04-polish_check_quick|07-04]] polish, check, quick
- [[specs/agentctl_commands/chains/07-cli_runner/07-05-chain_gate_bench_t|07-05]] chain-gate, bench, t
- [[specs/agentctl_commands/chains/07-cli_runner/07-06-gen_deps_docs|07-06]] gen, deps, docs-check
- [[specs/agentctl_commands/chains/07-cli_runner/07-07-motion_plan_spec|07-07]] motion-check, plan-check, new-spec
- [[specs/agentctl_commands/chains/08-commands/08-01-progress_status_estimates|08-01]] progress, status, estimates
- [[specs/agentctl_commands/chains/08-commands/08-02-agents_and_run_chain|08-02]] sandbox-settings, probe-context, run-chain
- [[specs/agentctl_commands/chains/08-commands/08-03-env_and_start|08-03]] env-check, dev-env, feature-start
- [[specs/agentctl_commands/chains/08-commands/08-04-plan_rollback_finish|08-04]] publish-plan, rollback, feature-finish
- [[specs/agentctl_commands/chains/08-commands/08-05-restack_run_sync|08-05]] restack, feature-run, gh-sync
- [[specs/agentctl_commands/chains/08-commands/08-06-switch_deleted|08-06]] publish-milestone; the switch deleted
- [[specs/agentctl_commands/chains/08-commands/08-07-command_table_pin|08-07]] Pin every command's options
- [[specs/agentctl_commands/chains/09-gate_call/09-01-gate_call|09-01]] GateCall
- [[specs/agentctl_commands/chains/09-gate_call/09-02-red_green_snap_calls|09-02]] Red, green and snap phases build GateCalls
- [[specs/agentctl_commands/chains/09-gate_call/09-03-polish_check_arbiter_calls|09-03]] Polish, check and the arbiter build GateCalls
- [[specs/agentctl_commands/chains/09-gate_call/09-04-chain_gate_calls|09-04]] The chain gate, review and fixer build GateCalls
- [[specs/agentctl_commands/chains/09-gate_call/09-05-gate_call_pin|09-05]] No gate argv literal left in the chain
- [[specs/agentctl_commands/chains/09-gate_call/09-06-allowlist_cases_moved|09-06]] Allowlist cases moved; the package guide's layout
- [[specs/agentctl_commands/chains/09-gate_call/09-07-allowlist_deleted|09-07]] The line-cap allowlist deleted
