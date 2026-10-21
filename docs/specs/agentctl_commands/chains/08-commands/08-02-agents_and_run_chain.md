---
id: 08-02
title: "sandbox-settings, probe-context, run-chain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D13, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/agents/presentation/commands/sandbox_settings_command.dart
  - tool/agentctl/lib/src/agents/presentation/commands/probe_context_command.dart
  - tool/agentctl/lib/src/chain/presentation/commands/run_chain_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/launcher_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:', 'IoProcessControl\(', 'ClaudeCli\(']
commit: "refactor(agentctl): sandbox-settings, probe-context and run-chain as commands"
---
# 08-02 · sandbox-settings, probe-context, run-chain

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

The three commands that print text or return a chain run's code are `AgentctlCommand` classes the runner dispatches (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `SandboxSettingsCommand` (`agents/presentation/commands/`): writes `JsonEncoder.withIndent('  ').convert(agentSettings(await sandboxLayout(ws, await resolveFlutterSdk(ws.shell), control: GetIt.instance<ProcessControl>()), role(arg(0, 'role')), tooling: '<state dir>/tooling'))` to `out`; returns 0.
- `ProbeContextCommand` (`agents/presentation/commands/`): options `role`, `model`; writes `await probeContext(ws, runnerFor: GetIt.instance<AgentRunnerFor>(), topic: arg(0, 'topic'), stepId: arg(1, 'step'), roleName: option('role') ?? 'implementer', model: option('model') ?? 'haiku')` to `out`; returns 0.
- `RunChainCommand` (`chain/presentation/commands/`): flag `retry`, options `override`, `reason`; returns `await runChainCommand(ws, arg(0, 'topic'), <arg(1, 'chain') as a chain number>, retry: …, gateOverride: wasParsed('override') ? GateOverride(<override>, <reason, missing → 'run-chain: missing --reason=<value>'>) : null)`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart` or `entry.dart`; `RestartNeeded` from a run still propagates to `lib/agentctl.dart`'s handler (exit 75).
