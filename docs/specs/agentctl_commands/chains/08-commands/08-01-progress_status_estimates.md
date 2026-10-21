---
id: 08-01
title: "progress, status, estimates"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D12, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/presentation/commands/progress_command.dart
  - tool/agentctl/lib/src/reporting/presentation/commands/status_command.dart
  - tool/agentctl/lib/src/reporting/presentation/commands/estimates_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:', 'IoProcessControl\(']
commit: "refactor(agentctl): progress, status and estimates as commands"
---
# 08-01 · progress, status, estimates

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

`progress`, `status` and `estimates` are command classes the runner dispatches; `status`'s pinned error now comes through the runner (A1, A3, A9).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.73.0` → `0.74.0` (this chain's only bump).
- `ProgressCommand` (`GateCommand`, in `plan/presentation/commands/`): `progress(ws, git, arg(0, 'topic'), clock.now(), chain: rest.length > 1 ? <rest[1] as a chain number> : null, status: rest.length > 2 ? rest[2] : null)`, the chain number parsed as `int.tryParse(s) ?? (throw GateError('"$s" is not a chain number'))`.
- `StatusCommand` (`AgentctlCommand`, in `reporting/presentation/commands/`): reads `StatusFile.read(StatePaths.forTopic(arg(0, 'topic')).status)` or throws `GateError('no run has written a status yet: $file')`; writes `renderStatus(record, now: clock.now().toUtc(), alive: GetIt.instance<ProcessControl>().isAlive).text` to `out`; returns 1 when dead, else 0.
- `EstimatesCommand` (`GateCommand`, in `reporting/presentation/commands/`): `estimates(ws, configured: GetIt.instance<ConfigRepositoryInterface>().board().orThrow()?.stepsPerDay ?? 10)`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart`; don't construct a `ProcessControl`.
