---
id: 07-07
title: "motion-check, plan-check, new-spec"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D14, D15, D17]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/commands/motion_check_command.dart
  - tool/agentctl/lib/src/plan/presentation/commands/plan_check_command.dart
  - tool/agentctl/lib/src/plan/presentation/commands/new_spec_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:']
commit: "refactor(agentctl): motion-check, plan-check and new-spec as commands"
---
# 07-07 · motion-check, plan-check, new-spec

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

`motion-check`, `plan-check` and `new-spec` are `GateCommand` classes the runner dispatches; the gate-output pins now run through `GateCommand` (A1, A3, A4, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `MotionCheckCommand`: `motionCheckGate(ws)`.
- `PlanCheckCommand`: `planCheck(ws, arg(0, 'topic'), configFiles: GetIt.instance<ConfigFiles>())`; a missing topic and a missing spec keep their messages (`plan-check: missing <topic>`, `no such spec: docs/specs/<topic>`).
- `NewSpecCommand`: `newSpec(ws, git, arg(0, 'name'), rest.length > 1 ? rest[1] : null, clock.now())`; its report topic is the name, which is the default first positional.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart` or `plan/presentation/plan_check.dart`.
