---
tags:
  - spec-note
topic: agentctl_commands
kind: term
---
# Commands

Every agentctl subcommand: its class, file, arguments and what its `switch` case in
`lib/agentctl.dart` calls. Files are under `tool/agentctl/lib/src/`; positionals in `<>` are
required (`arg(i, name)`), in `[]` optional (`rest.length > i`). Flags are `--name` booleans
(`addFlag(negatable: false)`) or `--name=<value>` options (`addOption`); "required" means the
case called `flag()`, which throws `<command>: missing --<name>=<value>` when absent (keep
that message; don't use `mandatory:`).

## Facts

| Command | Class (base) | File | Positionals | Flags | Report name | Calls |
| --- | --- | --- | --- | --- | --- | --- |
| `red` | `RedCommand` (gate) | `gates/presentation/commands/red_command.dart` | `<topic> <step>` | `--fix` | `<step>-red`, `<step>-red-fix` | `red(step(), fix:)` |
| `green` | `GreenCommand` (gate) | `…/green_command.dart` | `<topic> <step>` | — | `<step>-green` | `green(step())` |
| `snap` | `SnapCommand` (gate) | `…/snap_command.dart` | `<topic> <step>` | — | `<step>-snap` | `snap(step())` |
| `polish` | `PolishCommand` (gate) | `…/polish_command.dart` | `<topic> <step>` | `--verify`, `--then-verify` | `<step>-<result.gate>` | `polishVerify` or `polish(thenVerify:)` |
| `check` | `CheckCommand` (gate) | `…/check_command.dart` | `<topic> <step>` | `--config=` | `<step>-check` | `check(configFiles:, configPath:, selfHosting: AGENT_SELF_HOSTING == '1')` |
| `chain-gate` | `ChainGateCommand` (gate) | `…/chain_gate_command.dart` | `<topic> <chain>` | `--base=` required, `--no-cache` | `chain-gate-<chain>` | `workspaceGate(…, cache: GateCache from AGENT_CACHE_DIR)` |
| `quick` | `QuickCommand` (gate) | `…/quick_command.dart` | `[topic]` | `--since=` required, `--require-new-test=`, `--allow-removed=` | `quick` | `quick(…, allowRemoved: readAllowRemoved(…, files: ws.files))` |
| `bench` | `BenchCommand` (gate) | `…/bench_command.dart` | `[topic]` | `--write-baseline` | `bench` | `bench(writeBaseline:)` |
| `t` | `TestFilesCommand` (gate) | `…/test_files_command.dart` | `[files…]` | — | `t` | `testFiles(ws, rest)` |
| `gen` | `GenCommand` (gate) | `…/gen_command.dart` | `<package>` | — | `gen` | `generate(ws, package)` |
| `deps` | `DepsCommand` (gate) | `…/deps_command.dart` | — | — | `deps` | `deps(selfHosting: AGENT_SELF_HOSTING == '1')` |
| `docs-check` | `DocsCheckCommand` (gate) | `…/docs_check_command.dart` | — | — | `docs-check` | `docsCheck(ws)` |
| `motion-check` | `MotionCheckCommand` (gate) | `…/motion_check_command.dart` | — | — | `motion-check` | `motionCheckGate(ws)` |
| `plan-check` | `PlanCheckCommand` (gate) | `plan/presentation/commands/plan_check_command.dart` | `<topic>` | — | `plan-check` | `planCheck(ws, topic, configFiles:)` |
| `new-spec` | `NewSpecCommand` (gate) | `plan/presentation/commands/new_spec_command.dart` | `<name> [issue]` | — | `new-spec` | `newSpec(ws, git, name, issue, clock.now())` |
| `progress` | `ProgressCommand` (gate) | `plan/presentation/commands/progress_command.dart` | `<topic> [chain] [status]` | — | `progress` | `progress(…, chain: _int, status:)` |
| `status` | `StatusCommand` (int) | `reporting/presentation/commands/status_command.dart` | `<topic>` | — | — | `StatusFile.read`, `renderStatus(alive: ProcessControl.isAlive)`; text, exit 1 when dead |
| `estimates` | `EstimatesCommand` (gate) | `reporting/presentation/commands/estimates_command.dart` | — | — | `estimates` | `estimates(configured: board()?.stepsPerDay ?? 10)` |
| `sandbox-settings` | `SandboxSettingsCommand` (int) | `agents/presentation/commands/sandbox_settings_command.dart` | `<role>` | — | — | `sandboxLayout`, `agentSettings`; indented JSON, exit 0 |
| `probe-context` | `ProbeContextCommand` (int) | `agents/presentation/commands/probe_context_command.dart` | `<topic> <step>` | `--role=` (implementer), `--model=` (haiku) | — | `probeContext(runnerFor: AgentRunnerFor)`; text, exit 0 |
| `run-chain` | `RunChainCommand` (int) | `chain/presentation/commands/run_chain_command.dart` | `<topic> <chain>` | `--retry`, `--override=`, `--reason=` (required with `--override`) | — | `runChainCommand(…)`'s code |
| `feature-start` | `FeatureStartCommand` (gate) | `feature/presentation/commands/feature_start_command.dart` | `<topic> [issue]` | `--force`, `--self-hosting` | `feature-start` | `requireTools`, `resolveFlutterSdk`, `requireSdkUnchanged`, `featureStart` |
| `publish-plan` | `PublishPlanCommand` (gate) | `…/publish_plan_command.dart` | `<topic>` | — | `publish-plan` | `requireTools`, `publishPlan(…, configFiles:, clock:)` |
| `rollback` | `RollbackCommand` (gate) | `…/rollback_command.dart` | `<topic> <step>` | `--yes` | `rollback` | `requireTools`, lock, `rollback` |
| `feature-finish` | `FeatureFinishCommand` (gate) | `…/feature_finish_command.dart` | `<topic>` | `--yes` | `feature-finish` | `requireTools`, lock, `featureFinish` |
| `restack` | `RestackCommand` (gate) | `…/restack_command.dart` | `<topic>` | — | `restack` | `requireTools`, lock, `restack` → `GateResult('restack')` |
| `feature-run` | `FeatureRunCommand` (int) | `…/feature_run_command.dart` | `<topic>` | `--retry` | — | `featureRun(runChain: runChainCommand)`'s code |
| `gh-sync` | `GhSyncCommand` (gate) | `…/gh_sync_command.dart` | `<topic>` | — | `gh-sync` | `requireTools`, `ghSync(…, read: TrustedRoot.read)` |
| `publish-milestone` | `PublishMilestoneCommand` (gate) | `…/publish_milestone_command.dart` | `<slug>` | — | `publish-milestone` | `requireTools`, `publishMilestone`; no board config is a `GateError` |
| `env-check` | `EnvCheckCommand` (gate) | `…/env_check_command.dart` | — | — | `env-check` | `envCheck(ws)` |
| `dev-env` | `DevEnvCommand` (gate) | `…/dev_env_command.dart` | — | — | `dev-env` | `writeDummyEnv` → `GateResult('dev-env')` |

- `…/` repeats the folder of the row above it.
- `description` of each class is the command's line of today's `usage` text in
  `lib/agentctl.dart`, its continuation lines joined.
- A `(gate)` class extends `GateCommand` and overrides `reportName` only where the table names
  something other than the command; an `(int)` class extends `AgentctlCommand` and prints what
  its case printed.

## Decisions

D12, D15
