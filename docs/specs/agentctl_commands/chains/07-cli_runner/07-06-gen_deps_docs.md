---
id: 07-06
title: "gen, deps, docs-check"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/commands/gen_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/deps_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/docs_check_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart test/edit_hook_test.dart"
forbid: ['\bprint\(', 'mandatory:']
commit: "refactor(agentctl): gen, deps and docs-check as commands"
---
# 07-06 · gen, deps, docs-check

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

`gen`, `deps` and `docs-check` are `GateCommand` classes the runner dispatches; the post-edit hook's `$AGENT_BIN deps` still reads the same JSON (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `GenCommand`: `generate(ws, arg(0, 'package'))` (from `commands/agent_tools.dart`).
- `DepsCommand`: `deps(ws, selfHosting: Platform.environment['AGENT_SELF_HOSTING'] == '1')`; the JSON keys the hook reads (`ok`, `problems`, `tail`, `error`, `summary`) don't change.
- `DocsCheckCommand`: `docsCheck(ws)`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart`, `bin/gen.dart` or `lib/src/commands/gen.dart` (`test/gen_entry_test.dart` pins its imports).
