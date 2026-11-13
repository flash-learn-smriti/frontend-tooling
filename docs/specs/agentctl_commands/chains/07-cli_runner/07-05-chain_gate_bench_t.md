---
id: 07-05
title: "chain-gate, bench, t"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D14, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/commands/chain_gate_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/bench_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/test_files_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:']
commit: "refactor(agentctl): chain-gate, bench and t as commands"
---
# 07-05 · chain-gate, bench, t

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

`chain-gate`, `bench` and `t` are `GateCommand` classes the runner dispatches (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `ChainGateCommand`: option `base` (missing → `GateError('chain-gate: missing --base=<value>\n$usage')`), flag `no-cache`; `gate()` returns `workspaceGate(ws, git, 'chain-gate', base, cache: …, noCache: …)` with the cache built as the case did from `Platform.environment['AGENT_CACHE_DIR']` (`GateCache(cacheDir, arg(1, 'chain'), files: ws.files)` when set and non-empty); `reportName` `'chain-gate-${arg(1, 'chain')}'`.
- `BenchCommand`: flag `write-baseline`; `bench(ws, writeBaseline: …)`.
- `TestFilesCommand`, name `t`: `testFiles(ws, argResults!.rest)`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart` or `workspace_gate.dart`; the gate cache stays keyed by the chain argument.
