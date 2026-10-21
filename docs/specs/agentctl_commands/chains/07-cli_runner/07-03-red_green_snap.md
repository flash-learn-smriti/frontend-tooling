---
id: 07-03
title: "red, green, snap"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/commands/red_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/green_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/snap_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:']
commit: "refactor(agentctl): red, green and snap as commands"
---
# 07-03 · red, green, snap

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

`red`, `green` and `snap` are `GateCommand` classes the runner dispatches (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (07-01 bumped it).
- `RedCommand`: flag `fix`; `gate()` loads the step context (`StepContext.load(ws, arg(0, 'topic'), arg(1, 'step'), git: …)`) and returns `red(ctx, fix: argResults!.flag('fix'))`; `reportName` is `'${arg(1, 'step')}-${argResults!.flag('fix') ? 'red-fix' : 'red'}'`.
- `GreenCommand`: `green(ctx)`; `reportName` `'${arg(1, 'step')}-green'`. `SnapCommand`: `snap(ctx)`; `reportName` `'${arg(1, 'step')}-snap'`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart` or the gate functions in `lib/src/commands/`.
