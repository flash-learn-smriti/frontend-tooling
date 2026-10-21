---
id: 08-03
title: "env-check, dev-env, feature-start"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D13, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/commands/env_check_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/dev_env_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_start_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:', 'BoardRepository\(']
commit: "refactor(agentctl): env-check, dev-env and feature-start as commands"
---
# 08-03 · env-check, dev-env, feature-start

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/repo_for|RepoFor]].

## Goal

`env-check`, `dev-env` and `feature-start` are `GateCommand` classes in the `feature` area (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `EnvCheckCommand`: `envCheck(ws)`. `DevEnvCommand`: the case's `writeDummyEnv(ws)` and its `GateResult('dev-env', …)`, summary strings unchanged.
- `FeatureStartCommand`: flags `force`, `self-hosting`; `gate()` runs, in the case's order, `requireTools(ws)`, `GetIt.instance<ConfigRepositoryInterface>().board().orThrow()`, `resolveFlutterSdk(ws.shell)`, `requireSdkUnchanged(ws.shell, sdk)`, then `featureStart(ws, arg(0, 'topic'), rest.length > 1 ? rest[1] : null, sdk, say, gh: …, board: c == null ? null : boardFor(c.board), repoFor: GetIt.instance<RepoFor>(), force: …, selfHosting: …)`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart`; don't construct a `BoardRepository` (the construction rule allows it only in `data/` and the entry points).
