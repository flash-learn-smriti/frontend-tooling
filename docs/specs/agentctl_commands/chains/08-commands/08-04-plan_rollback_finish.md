---
id: 08-04
title: "publish-plan, rollback, feature-finish"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D13, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/commands/publish_plan_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/rollback_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_finish_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:', 'BoardRepository\(']
commit: "refactor(agentctl): publish-plan, rollback and feature-finish as commands"
---
# 08-04 · publish-plan, rollback, feature-finish

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/repo_for|RepoFor]].

## Goal

`publish-plan`, `rollback` and `feature-finish` are `GateCommand` classes in the `feature` area (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `PublishPlanCommand`: `requireTools(ws)`, then the board config, then `publishPlan(ws, arg(0, 'topic'), gh, say, board: …, config: c, read: GetIt.instance<TrustedRoot>().read, repoFor: …, clock: clock, configFiles: GetIt.instance<ConfigFiles>())`.
- `RollbackCommand`: flag `yes`; `requireTools(ws)`; `final lock = RunLock.acquire(StatePaths.forTopic(arg(0, 'topic')).runLock)`; `rollback(ws, arg(0, 'topic'), arg(1, 'step'), gh, say, yes: …, repoFor: …)` inside `try`, `lock.release()` in `finally`.
- `FeatureFinishCommand`: flag `yes`; `requireTools(ws)`, the board config, the same lock, `featureFinish(ws, arg(0, 'topic'), gh, say, yes: …, board: …, repoFor: …)`, release in `finally`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart`; keep each case's order of `requireTools`, config read and lock exactly.
