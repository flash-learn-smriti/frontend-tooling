---
id: 08-06
title: "publish-milestone; the switch deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D9, D14, D15, D20, D29]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/commands/publish_milestone_command.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart test/core/cli/agentctl_runner_test.dart test/launcher_test.dart"
forbid: ['\bprint\(', 'mandatory:', '\bswitch \(command\)']
commit: "refactor(agentctl): the last command moves and the dispatch switch goes"
---
# 08-06 · publish-milestone; the switch deleted

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/cli_contract|CLI contract]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_runner|AgentctlRunner]].

## Goal

Every command is a class; `lib/agentctl.dart` has no `switch`, no hand-written usage, and is under the cap and off the allowlist (A2, A3, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `PublishMilestoneCommand` (`GateCommand`): `requireTools(ws)`; the board config or `GateError('tool/agentctl/config.yaml not found — publish-milestone needs the board config')`; `publishMilestone(ws, arg(0, 'slug'), gh: …, board: boardFor(c.board), config: c, repo: repoFor(ws), say: say)`. Commit the regenerated `injection.config.dart`.
- `lib/agentctl.dart`, `run(argv)`: `configureDependencies(GetIt.instance)` and the runner now come before `Workspace.discover`; no arguments → `runner.usage` on stdout, exit 2; `-h`/`--help` anywhere in argv, `help`, or a first argument the runner doesn't know → `runner.dispatch(argv)` (usage exit 0, or the `unknown command` error), all before `Workspace.discover` (D29). Otherwise today's setup and registrations, then `runner.dispatch(argv)` inside the same `try`/`finally`.
- Delete the `switch`, `usage`, `flag`, `optionalFlag`, the shared tail, `_lockTopic` and `_int`; the setup keeps one positional reader for `topicRoot`'s topic, throwing `'$command: missing <topic>\n${runner.usage}'`. `_topicCommands` stays.
- `lib/src/core/layout/line_cap.dart`: delete the `'lib/agentctl.dart'` entry; `lineCapAllowlist` is now empty.

## Don't

- Apart from `configureDependencies` moving first, don't change the setup's order (discover, topic root, config, retry, run scope, registrations) or the `RestartNeeded` and `GateError` handlers.
- Don't edit the CLI pin files: they pass unchanged (D9 kept every pinned first line).
