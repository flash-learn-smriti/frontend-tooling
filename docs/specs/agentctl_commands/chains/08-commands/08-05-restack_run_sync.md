---
id: 08-05
title: "restack, feature-run, gh-sync"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D13, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/commands/restack_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_run_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/gh_sync_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart test/launcher_test.dart"
forbid: ['\bprint\(', 'mandatory:', 'BoardRepository\(']
commit: "refactor(agentctl): restack, feature-run and gh-sync as commands"
---
# 08-05 · restack, feature-run, gh-sync

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/repo_for|RepoFor]].

## Goal

`restack`, `feature-run` and `gh-sync` are command classes in the `feature` area (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `RestackCommand` (`GateCommand`): `requireTools(ws)`, `arg(0, 'topic')`, the board config, the topic lock around `restack(ws, topic, Plan.load(ws, topic), gh, board: …, repo: repoFor(ws))`, then `GateResult('restack', ok: true, summary: lines.isEmpty ? 'the stack is up to date' : lines.join('\n'))`.
- `FeatureRunCommand` (`AgentctlCommand`): flag `retry`; `arg(0, 'topic')`, the board config, then returns `await featureRun(ws, topic, gh: …, board: …, say: say, runChain: (n) => runChainCommand(ws, topic, n, retry: …))`.
- `GhSyncCommand` (`GateCommand`): `requireTools(ws)`, the board config, `ghSync(ws, arg(0, 'topic'), gh, say, board: …, config: c, read: GetIt.instance<TrustedRoot>().read, repoFor: …)`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart`, `stack.dart` or `tracking.dart`.
