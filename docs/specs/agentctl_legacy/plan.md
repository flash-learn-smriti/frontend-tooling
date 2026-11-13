---
tags:
  - spec
topic: agentctl_legacy
format: 4
---
# Agentctl legacy — plan

Requirement: [[specs/agentctl_legacy/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (its feature `agentctl_modules`). Builds on
[[specs/agentctl_commands/plan|agentctl_commands]] (the import-only `check` rule, the command classes).

Every chain is an agent chain on `tool/agentctl` under `self_hosting: true` (D1); there is no human
chain. Steps are `tdd: refactor` except the rule and port steps, which are `strict`: 01-01, 04-04,
06-07, 07-01 … 07-03, 12-04, 20-02, 20-03. Before chain 01, see D17.

- Where things go: [[specs/agentctl_legacy/notes/placement_map|placement map]], [[specs/agentctl_legacy/notes/move_rules|move rules]].
- The new ports: [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]], [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]].
- How defaults leave: [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]]. The rules: [[specs/agentctl_legacy/notes/layout_rules|layout rules]].
- Existing types the steps name: [[specs/agentctl_legacy/notes/git_repository|GitRepository]], [[specs/agentctl_legacy/notes/file_store|FileStore]], [[specs/agentctl_legacy/notes/gate_error|GateError]], [[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]], [[specs/agentctl_legacy/notes/board_repository_interface|BoardRepositoryInterface]], [[specs/agentctl_legacy/notes/git_hub|GitHub]].
- What each step runs: [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

Order: core's rule first (01), then the barrels and the splits the import rules force (02–03), the
typedefs and the environment (04–06), the git port (07–09), the remaining defaults and the
construction rule (09–12), the moves leaves first (12–19), and the composition, the last two rules
and the package guide (20).

## Decisions

- [[specs/agentctl_legacy/notes/d1_self_hosting|D1 — self hosting]]
- [[specs/agentctl_legacy/notes/d2_scope|D2 — everything in one feature]]
- [[specs/agentctl_legacy/notes/d3_tests_move|D3 — tests move with their file]]
- [[specs/agentctl_legacy/notes/d4_versions|D4 — a patch per chain]]
- [[specs/agentctl_legacy/notes/d5_core_imports|D5 — what core may import]]
- [[specs/agentctl_legacy/notes/d6_rule_cases|D6 — rule cases renamed]]
- [[specs/agentctl_legacy/notes/d7_entry|D7 — the run-chain composition]]
- [[specs/agentctl_legacy/notes/d8_host_environment|D8 — the host environment]]
- [[specs/agentctl_legacy/notes/d9_pins|D9 — pin the result]]
- [[specs/agentctl_legacy/notes/d10_git_methods|D10 — the git methods]]
- [[specs/agentctl_legacy/notes/d11_placement|D11 — the placement map]]
- [[specs/agentctl_legacy/notes/d12_trusted_root|D12 — the trusted root's git]]
- [[specs/agentctl_legacy/notes/d13_data_defaults|D13 — defaults inside data]]
- [[specs/agentctl_legacy/notes/d14_additive|D14 — signature changes stay additive]]
- [[specs/agentctl_legacy/notes/d15_moves|D15 — how a file moves]]
- [[specs/agentctl_legacy/notes/d16_out_of_scope|D16 — out of scope]]
- [[specs/agentctl_legacy/notes/d17_before_chain_01|D17 — before chain 01]]
- [[specs/agentctl_legacy/notes/d18_forced_splits|D18 — splits the import rules force]]
- [[specs/agentctl_legacy/notes/d19_docs_check_listing|D19 — docs-check lists with -z]]
- [[specs/agentctl_legacy/notes/d20_package_guide|D20 — the package guide]]
- [[specs/agentctl_legacy/notes/d21_verify|D21 — verify]]
- [[specs/agentctl_legacy/notes/d22_discover|D22 — finding the root]]
- [[specs/agentctl_legacy/notes/d23_commands_resolve|D23 — commands resolve adapters]]
- [[specs/agentctl_legacy/notes/d24_state_paths|D24 — state paths take their environment]]
- [[specs/agentctl_legacy/notes/d25_repo_environment|D25 — Repo carries the environment]]
- [[specs/agentctl_legacy/notes/d26_no_properties|D26 — no property tests]]

## Facts found while planning

Paths are under `tool/agentctl/`. Line numbers are from the tree this plan was written on.

### The check gate and step size

- A move is two paths: `changesSince` runs `git diff --no-renames --name-status` (`lib/src/workspace/data/repositories/git_repository.dart:73-90`), and `_importsOnly` exempts only a modified (`M`) file (`lib/src/gates/presentation/check_gate.dart:225-232`), so a deleted or added file outside `files:` is reported. Hence one move per step (D2).
- Test files and generated files (`isGenerated`, `lib/src/dart_source.dart:120-124`) never count against `files:`; `bin/`, `AGENTS.md` and other non-test files do (`check_gate.dart:200-208`).
- The refactor verdict counts case names and assertions across all of `test/`, ignoring the file, so a moved test keeps its cases (`lib/src/gates/presentation/refactor_verdict.dart:86-125`, `lib/src/refactor_cases.dart:17-37`).
- `brief_tokens` is 15000 (`config.yaml:16`); a brief lists `files:` paths without their contents.

### Layout rules today

- `importIssues` skips legacy importers and legacy targets and follows no `export` (`lib/src/core/layout/layout_rules.dart:32-70`); `placementIssues` skips paths with fewer than four parts, so `lib/src/*.dart` is never judged (`:76-94`); `legacyFolders` is `['commands', 'orchestrator']` (`:73`).
- `core/` already reaches legacy files: `core/failure_bridge.dart` → `orchestrator/retry.dart`, `result.dart`; `core/di/run_scope.dart` → `ledger`, `paths`, `retry`, `result`, `shell`, `workspace`; `core/cli/agentctl_command.dart` → `result`, `spec`, `workspace`; `core/layout/*` → `dart_source.dart`.
- `constructedOnlyInData` (`lib/src/core/layout/construction_rules.dart:3-14`) lacks the system adapters; `_exempt` (`:45-50`) names `lib/src/orchestrator/entry.dart`. `directIoIssues` (`lib/src/core/layout/direct_io_rules.dart:3-12`) does not catch `Platform.environment`.
- The existing case `a core file importing any area is reported (A6)` uses `lib/src/core/di/root.dart` (`test/core/layout/import_rules_test.dart:62-76`), which 01-01 makes legal.

### Barrels, typedefs, cycles

- `shell.dart` re-exports `workspace/data/io_shell.dart`; `orchestrator/claude.dart` re-exports `agents/data/claude_cli.dart` and `stream_parser.dart`: hidden `data/` imports.
- `typedef GitHub` (`lib/src/orchestrator/github.dart:13`) is used in 17 lib files, `typedef Board` (`lib/src/orchestrator/board.dart:6`) in 9; `runGh` has no lib caller (only `test/github_cli_test.dart:530`).
- Cycles: `failure_bridge` → `retry` → `result` → `failure_bridge`; `orchestrator/claude.dart` ↔ `agents/data/*`; `feature/domain/local_env.dart` → `repo` → `secrets` → `local_env`; `chain_run` → `preflight`/`wrap_up` → `stack` → `chain_run`.
- `StreamParser` is built in `chain/presentation/agents/budget_guard.dart:52` and `commands/probe_context.dart:70`; `isGoldenImage` is used by `chain/presentation/run/committer.dart:59`; `stack.dart:205` reads `ChainRun.infraCode`.

### Defaults, environment, git

- Every `= const` adapter default outside `data/` is in: `commands/deps.dart`, `commands/probe_context.dart`, `gate_cache.dart`, `orchestrator/{agent_settings,halt_memory,ledger,locks,paths,repo,retry,sdk_manifest,state_file,status,supervisor,tracking,trusted_root}.dart`, `result.dart`, `workspace.dart`. Inside `data/`: `io_shell.dart`, `config_repository.dart` (kept, D13); `gh_command.dart` builds through `state_file.dart`'s defaults and may not import `workspace/data/`.
- The root scope registers `FileStore`, `Clock`, `LockStore`, `ProcessControl`, `ConfigFiles`; `lib/agentctl.dart` registers `ConfigRepositoryInterface` and `AgentRunnerFor` per dispatch. `test/support/command_harness.dart` does not call `configureDependencies`.
- `Platform.environment` is read at `deps_applier.dart:39`, `feature_start.dart:151`, `agent_env.dart:36,38,65`, `run_config.dart:46`, `entry.dart:98`, `secrets.dart:40`, `paths.dart:23,124,134`, `check_command.dart:38`, `deps_command.dart:22`, `chain_gate_command.dart:32`, `agent_tools.dart:86`, `deps.dart:202`; `bin/gen.dart:48` keeps its own.
- `repo.dart:326` loads secrets from the process environment whenever a `Repo` has none, so `Repo` carries an environment (D25).
- Raw git: `workspace.dart:30` (`discover`, no `-c` hardening), `gate_cache.dart:75`, `spec.dart:71`, `trusted_root.dart:55,62,74` (`-C <dir>` through `_git`, `:83-92`), `native_assets.dart:35-43`, `deps.dart:44`, `docs_check.dart:326` (no `-z`), `agent_env.dart:47`, `package_baselines.dart:11,23`, `plan_check.dart:37`. No hand-written fake implements `GitRepositoryInterface`; tests mock it (`test/support/mocks.dart:51`) or use `GitRepository` over `Fixture.create()` (`test/_fixture.dart:117`).
- `Directory.current` would trip the direct-I/O rule in `lib/agentctl.dart`, hence `Workspace('.', …)` (D22).

### Baseline

- `tool/agentctl` is `0.90.0`; line coverage 89.9 % (D17). At the default concurrency the e2e and codegen cases time out under load; they pass when run alone.
- No repository path is non-ASCII (`git ls-files`), so `listFiles`' `-z` changes nothing for docs-check (D19).

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-core_rules/` | Core's import rule; GateResult, InfraFailure and dart_source into core | tool/agentctl |
| 02 | `chains/02-barrels/` | The re-export barrels deleted; the stream parser into agents/domain; github.dart split | tool/agentctl |
| 03 | `chains/03-splits_typedefs/` | Golden images, exit codes and chain issues split out; the typedefs leave the chain area | tool/agentctl |
| 04 | `chains/04-typedefs_host_env/` | The typedefs deleted; HostEnvironment and the first environment reads | tool/agentctl |
| 05 | `chains/05-env_deps/` | Environment reads: dependencies, feature start, agent env, probe context | tool/agentctl |
| 06 | `chains/06-env_entry/` | Environment reads: topic root, entry, secrets, state paths; the env rule | tool/agentctl |
| 07 | `chains/07-git_methods/` | Git methods; inputHash, docs-check, finding the root, self hosting at HEAD | tool/agentctl |
| 08 | `chains/08-git_callers/` | Git callers: trusted root, sandbox layout, deps, native assets | tool/agentctl |
| 09 | `chains/09-git_plan_defaults/` | Git callers in the plan checks; supervisor, retry and lock defaults | tool/agentctl |
| 10 | `chains/10-defaults_state/` | Defaults: locks, status, halt memory, ledger, run records, gh command | tool/agentctl |
| 11 | `chains/11-defaults_workspace/` | Defaults: state file, feature start, SDK manifest, Workspace, deps | tool/agentctl |
| 12 | `chains/12-defaults_rule/` | Defaults: tracking, agent settings, probe context; the construction rule; first moves | tool/agentctl |
| 13 | `chains/13-moves_workspace/` | Moves: templates, state file, supervisor, locks, retry, SDK manifest, native assets | tool/agentctl |
| 14 | `chains/14-moves_workspace_plan/` | Moves: trusted root, repo, workspace, spec, milestone, spec docs, step context | tool/agentctl |
| 15 | `chains/15-moves_gates_domain/` | Moves: the gates' domain helpers | tool/agentctl |
| 16 | `chains/16-moves_gates/` | Moves: the gate implementations | tool/agentctl |
| 17 | `chains/17-moves_chain/` | Moves: motion check, agent tools, state paths, gate override, halt memory, ledger, status | tool/agentctl |
| 18 | `chains/18-moves_feature/` | Moves: PR body, agent settings, probe context, secrets, tracking, stack, lifecycle | tool/agentctl |
| 19 | `chains/19-moves_reporting/` | Moves: publish milestone, estimates, run notes, run stats | tool/agentctl |
| 20 | `chains/20-final/` | The run-chain composition into core/di; the last rules; the package guide | tool/agentctl |

- [[specs/agentctl_legacy/chains/01-core_rules/01-01-core_imports|01-01]] core/di may import any area, core/cli an area's domain
- [[specs/agentctl_legacy/chains/01-core_rules/01-02-infra_failure|01-02]] InfraFailure into core
- [[specs/agentctl_legacy/chains/01-core_rules/01-03-result_core|01-03]] GateResult and GateError into core; writeReport into core/cli
- [[specs/agentctl_legacy/chains/01-core_rules/01-04-dart_source_core|01-04]] dart_source into core
- [[specs/agentctl_legacy/chains/02-barrels/02-01-config_barrel|02-01]] config.dart deleted
- [[specs/agentctl_legacy/chains/02-barrels/02-02-git_barrel|02-02]] git.dart deleted
- [[specs/agentctl_legacy/chains/02-barrels/02-03-shell_barrel|02-03]] shell.dart deleted
- [[specs/agentctl_legacy/chains/02-barrels/02-04-stream_event_domain|02-04]] StreamEvent into agents/domain
- [[specs/agentctl_legacy/chains/02-barrels/02-05-stream_parser_domain|02-05]] StreamParser into agents/domain
- [[specs/agentctl_legacy/chains/02-barrels/02-06-claude_barrel|02-06]] claude.dart deleted
- [[specs/agentctl_legacy/chains/02-barrels/02-07-github_split|02-07]] runGh into gh_command; workflowLabels into github/domain
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-01-golden_images|03-01]] isGoldenImage and goldenImagesOf into gates/domain
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-02-exit_codes|03-02]] ChainRun's exit codes into chain/domain
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-03-chain_issue_domain|03-03]] chain_issue into feature/domain
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-04-typedefs_run|03-04]] The interfaces by name: run_context, run_access, chain_run_scope
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-05-typedefs_preflight|03-05]] The interfaces by name: preflight, wrap_up, halt_reporter
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-06-typedefs_review|03-06]] The interfaces by name: review_poster, finding_fixer, spec_issues
- [[specs/agentctl_legacy/chains/03-splits_typedefs/03-07-typedefs_reporter|03-07]] The interfaces by name: github_reporter, rollback
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-01-typedefs_feature|04-01]] The interfaces by name: publish_plan, feature_finish, feature_start
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-02-typedefs_orchestrator|04-02]] The interfaces by name: stack, lifecycle, milestones
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-03-typedefs_deleted|04-03]] tracking by the interfaces; board.dart and github.dart deleted
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-04-host_environment|04-04]] HostEnvironment
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-05-env_commands|04-05]] check and chain-gate read their flags from HostEnvironment
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-06-env_generate|04-06]] generate takes the host environment
- [[specs/agentctl_legacy/chains/04-typedefs_host_env/04-07-env_paths_optional|04-07]] State paths accept a host environment
- [[specs/agentctl_legacy/chains/05-env_deps/05-01-env_leaves|05-01]] SDK checks, deps and DepsApplier accept a host environment
- [[specs/agentctl_legacy/chains/05-env_deps/05-02-env_run_scope|05-02]] Dependencies, DepsPhase and PlanAmender get the host environment
- [[specs/agentctl_legacy/chains/05-env_deps/05-03-env_step_deps|05-03]] step-deps and deps pass the host environment
- [[specs/agentctl_legacy/chains/05-env_deps/05-04-env_deps_required|05-04]] deps and DepsApplier require the host environment
- [[specs/agentctl_legacy/chains/05-env_deps/05-05-env_feature_start|05-05]] feature-start uses the host environment
- [[specs/agentctl_legacy/chains/05-env_deps/05-06-env_agent_env|05-06]] Agent env accepts a host environment; sandbox-settings passes it
- [[specs/agentctl_legacy/chains/05-env_deps/05-07-env_probe|05-07]] probe-context takes the host environment
- [[specs/agentctl_legacy/chains/06-env_entry/06-01-env_topic_root|06-01]] topicRoot requires an environment; Repo accepts one
- [[specs/agentctl_legacy/chains/06-env_entry/06-02-env_run_chain|06-02]] runChainCommand takes the host environment
- [[specs/agentctl_legacy/chains/06-env_entry/06-03-env_secrets|06-03]] SecretSet and Repo require the environment
- [[specs/agentctl_legacy/chains/06-env_entry/06-04-env_finish_status|06-04]] feature-finish and status build their state paths
- [[specs/agentctl_legacy/chains/06-env_entry/06-05-env_rollback_restack|06-05]] rollback and restack build their state paths
- [[specs/agentctl_legacy/chains/06-env_entry/06-06-env_required|06-06]] State paths, SDK checks and agent env require the environment
- [[specs/agentctl_legacy/chains/06-env_entry/06-07-env_rule|06-07]] Platform.environment is direct I/O
- [[specs/agentctl_legacy/chains/07-git_methods/07-01-git_refs|07-01]] topLevel, mainWorktree, commonDir, configValue
- [[specs/agentctl_legacy/chains/07-git_methods/07-02-git_files|07-02]] showFile and listFiles
- [[specs/agentctl_legacy/chains/07-git_methods/07-03-git_history|07-03]] mergeBase and commitsOn
- [[specs/agentctl_legacy/chains/07-git_methods/07-04-git_input_hash|07-04]] inputHash lists through the git port
- [[specs/agentctl_legacy/chains/07-git_methods/07-05-git_docs_check|07-05]] docs-check lists through the git port
- [[specs/agentctl_legacy/chains/07-git_methods/07-06-git_discover|07-06]] The root comes from topLevel; Workspace.discover deleted
- [[specs/agentctl_legacy/chains/07-git_methods/07-07-git_self_hosting|07-07]] selfHostingAtHead reads through the git port
- [[specs/agentctl_legacy/chains/08-git_callers/08-01-git_trusted_root|08-01]] TrustedRoot.resolve uses the git port
- [[specs/agentctl_legacy/chains/08-git_callers/08-02-git_probe|08-02]] probe-context takes the git port
- [[specs/agentctl_legacy/chains/08-git_callers/08-03-git_sandbox_optional|08-03]] sandboxLayout accepts the git port
- [[specs/agentctl_legacy/chains/08-git_callers/08-04-git_sandbox_required|08-04]] sandboxLayout requires the git port
- [[specs/agentctl_legacy/chains/08-git_callers/08-05-git_deps_optional|08-05]] pubspecProblems and deps accept the git port
- [[specs/agentctl_legacy/chains/08-git_callers/08-06-git_deps_required|08-06]] Gate runner and Dependencies pass the git port; deps requires it
- [[specs/agentctl_legacy/chains/08-git_callers/08-07-git_native_assets|08-07]] Native assets find the main checkout through the git port
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-01-git_plan_check|09-01]] plan-check's done steps through commitsOn
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-02-git_baselines_optional|09-02]] packageBaselines accepts the git port
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-03-git_baselines_callers|09-03]] Preflight, the plan checker and publish-plan pass the git port
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-04-git_baselines_required|09-04]] packageBaselines requires the git port
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-05-def_supervisor|09-05]] Supervisor's process control required; entry passes its adapters
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-06-def_retry|09-06]] InfraRetry's clock required
- [[specs/agentctl_legacy/chains/09-git_plan_defaults/09-07-def_lock_callers|09-07]] Lock commands pass the lock store and clock
- [[specs/agentctl_legacy/chains/10-defaults_state/10-01-def_locks_status|10-01]] Locks and StatusFile require their adapters
- [[specs/agentctl_legacy/chains/10-defaults_state/10-02-def_halt_memory|10-02]] HaltRecord requires its adapters; preflight passes clocks
- [[specs/agentctl_legacy/chains/10-defaults_state/10-03-def_in_progress_callers|10-03]] InProgress.load callers pass their clock
- [[specs/agentctl_legacy/chains/10-defaults_state/10-04-def_ledger|10-04]] Ledger and InProgress require their adapters
- [[specs/agentctl_legacy/chains/10-defaults_state/10-05-def_run_records|10-05]] RunRecords and the GitHub reporter pass their clock to readJson
- [[specs/agentctl_legacy/chains/10-defaults_state/10-06-def_gh_optional|10-06]] ghCommand accepts a file store
- [[specs/agentctl_legacy/chains/10-defaults_state/10-07-def_gh_required|10-07]] ghCommand and runGh require the file store
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-01-def_state_file|11-01]] state_file requires its adapters
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-02-def_feature_start|11-02]] featureStart takes a clock; its workspaces pass files
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-03-def_sdk_unchanged|11-03]] requireSdkUnchanged takes files; entry's workspace passes them
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-04-def_trusted_root|11-04]] TrustedRoot and gitDirOf require their file store
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-05-def_workspace|11-05]] Workspace requires its file store
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-06-def_sdk_manifest|11-06]] sdk_manifest requires its file store; Dependencies gets a clock
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-07-def_step_deps_clock|11-07]] step-deps and deps pass a clock
- [[specs/agentctl_legacy/chains/11-defaults_workspace/11-08-def_deps_cache|11-08]] deps, markResolved and GateCache require their adapters
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-01-def_tracking|12-01]] chainFields requires its clock; gh-sync passes one
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-02-def_agent_settings|12-02]] Agent settings require their file store
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-03-def_probe|12-03]] probe-context takes its adapters from its command
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-04-construction_rule|12-04]] System adapters are built at the edges
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-05-move_trailers|12-05]] trailers into workspace/domain
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-06-move_roles|12-06]] roles into agents/domain
- [[specs/agentctl_legacy/chains/12-defaults_rule/12-07-move_protected_paths|12-07]] protected_paths into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-01-move_templates|13-01]] templates into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-02-move_state_file|13-02]] state_file into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-03-move_supervisor|13-03]] supervisor into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-04-move_locks|13-04]] locks into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-05-move_retry|13-05]] retry into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-06-move_sdk_manifest|13-06]] sdk_manifest into workspace/domain
- [[specs/agentctl_legacy/chains/13-moves_workspace/13-07-move_native_assets|13-07]] native_assets into workspace/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-01-move_trusted_root|14-01]] trusted_root into workspace/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-02-move_repo|14-02]] repo into workspace/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-03-move_workspace|14-03]] workspace into workspace/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-04-move_spec|14-04]] spec into plan/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-05-move_milestone|14-05]] milestone into plan/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-06-move_spec_docs|14-06]] spec_docs into plan/domain
- [[specs/agentctl_legacy/chains/14-moves_workspace_plan/14-07-move_step_context|14-07]] step_context into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-01-move_refactor_cases|15-01]] refactor_cases into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-02-move_flutter_tests|15-02]] flutter_tests into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-03-move_diff_coverage|15-03]] diff_coverage into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-04-move_gate_cache|15-04]] gate_cache into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-05-move_deps|15-05]] deps into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-06-move_gen|15-06]] gen into gates/domain
- [[specs/agentctl_legacy/chains/15-moves_gates_domain/15-07-move_agentctl_codegen|15-07]] agentctl_codegen into gates/domain
- [[specs/agentctl_legacy/chains/16-moves_gates/16-01-move_gates|16-01]] gate_runner into gates/domain
- [[specs/agentctl_legacy/chains/16-moves_gates/16-02-move_red_gate|16-02]] red into gates/presentation
- [[specs/agentctl_legacy/chains/16-moves_gates/16-03-move_green_gate|16-03]] green into gates/presentation
- [[specs/agentctl_legacy/chains/16-moves_gates/16-04-move_polish_gate|16-04]] polish into gates/presentation
- [[specs/agentctl_legacy/chains/16-moves_gates/16-05-move_snap_gate|16-05]] snap into gates/presentation
- [[specs/agentctl_legacy/chains/16-moves_gates/16-06-move_bench_gate|16-06]] bench into gates/presentation
- [[specs/agentctl_legacy/chains/16-moves_gates/16-07-move_docs_check|16-07]] docs_check into gates/presentation
- [[specs/agentctl_legacy/chains/17-moves_chain/17-01-move_motion_check|17-01]] motion_check into gates/presentation
- [[specs/agentctl_legacy/chains/17-moves_chain/17-02-move_agent_tools|17-02]] agent_tools into gates/presentation
- [[specs/agentctl_legacy/chains/17-moves_chain/17-03-move_state_paths|17-03]] paths into chain/domain
- [[specs/agentctl_legacy/chains/17-moves_chain/17-04-move_gate_override|17-04]] gate_override into chain/domain
- [[specs/agentctl_legacy/chains/17-moves_chain/17-05-move_halt_memory|17-05]] halt_memory into chain/domain
- [[specs/agentctl_legacy/chains/17-moves_chain/17-06-move_ledger|17-06]] ledger into chain/domain
- [[specs/agentctl_legacy/chains/17-moves_chain/17-07-move_status_file|17-07]] status into chain/domain
- [[specs/agentctl_legacy/chains/18-moves_feature/18-01-move_pr_body|18-01]] pr_body into chain/domain
- [[specs/agentctl_legacy/chains/18-moves_feature/18-02-move_agent_settings|18-02]] agent_settings into agents/domain
- [[specs/agentctl_legacy/chains/18-moves_feature/18-03-move_probe_context|18-03]] probe_context into agents/presentation
- [[specs/agentctl_legacy/chains/18-moves_feature/18-04-move_secrets|18-04]] secrets into feature/domain
- [[specs/agentctl_legacy/chains/18-moves_feature/18-05-move_tracking|18-05]] tracking into feature/domain
- [[specs/agentctl_legacy/chains/18-moves_feature/18-06-move_stack|18-06]] stack into feature/domain
- [[specs/agentctl_legacy/chains/18-moves_feature/18-07-move_lifecycle|18-07]] lifecycle into feature/presentation
- [[specs/agentctl_legacy/chains/19-moves_reporting/19-01-move_publish_milestone|19-01]] milestones into feature/presentation
- [[specs/agentctl_legacy/chains/19-moves_reporting/19-02-move_estimates|19-02]] estimates into reporting/domain
- [[specs/agentctl_legacy/chains/19-moves_reporting/19-03-move_run_notes|19-03]] run_notes into reporting/domain
- [[specs/agentctl_legacy/chains/19-moves_reporting/19-04-move_run_stats|19-04]] run_stats into reporting/domain
- [[specs/agentctl_legacy/chains/20-final/20-01-move_entry|20-01]] The run-chain composition into core/di
- [[specs/agentctl_legacy/chains/20-final/20-02-construction_exemption|20-02]] orchestrator/entry.dart loses its construction exemption
- [[specs/agentctl_legacy/chains/20-final/20-03-placement_rule|20-03]] Nothing outside core and the areas
- [[specs/agentctl_legacy/chains/20-final/20-04-package_guide|20-04]] The package guide's layout

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.90.0 | 0.90.1 | 01-01 |
| tool/agentctl | 0.90.1 | 0.90.2 | 02-01 |
| tool/agentctl | 0.90.2 | 0.90.3 | 03-01 |
| tool/agentctl | 0.90.3 | 0.90.4 | 04-01 |
| tool/agentctl | 0.90.4 | 0.90.5 | 05-01 |
| tool/agentctl | 0.90.5 | 0.90.6 | 06-01 |
| tool/agentctl | 0.90.6 | 0.90.7 | 07-01 |
| tool/agentctl | 0.90.7 | 0.90.8 | 08-01 |
| tool/agentctl | 0.90.8 | 0.90.9 | 09-01 |
| tool/agentctl | 0.90.9 | 0.90.10 | 10-01 |
| tool/agentctl | 0.90.10 | 0.90.11 | 11-01 |
| tool/agentctl | 0.90.11 | 0.90.12 | 12-01 |
| tool/agentctl | 0.90.12 | 0.90.13 | 13-01 |
| tool/agentctl | 0.90.13 | 0.90.14 | 14-01 |
| tool/agentctl | 0.90.14 | 0.90.15 | 15-01 |
| tool/agentctl | 0.90.15 | 0.90.16 | 16-01 |
| tool/agentctl | 0.90.16 | 0.90.17 | 17-01 |
| tool/agentctl | 0.90.17 | 0.90.18 | 18-01 |
| tool/agentctl | 0.90.18 | 0.90.19 | 19-01 |
| tool/agentctl | 0.90.19 | 0.90.20 | 20-01 |
