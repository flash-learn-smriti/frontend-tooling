---
id: 04-06
title: "generate takes the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D16]
read: []
files:
  - tool/agentctl/lib/src/commands/agent_tools.dart
  - tool/agentctl/lib/src/gates/presentation/commands/gen_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agent_tools_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): generate takes the host environment"
---
# 04-06 · generate takes the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`generate` reads `ENV` from the environment it is given (requirement 5).

## Do

- `agent_tools.dart`: `generate(Workspace ws, String package, {required HostEnvironment host})`, and `env: host['ENV'] ?? 'dev'`; drop `dart:io`.
- `gen_command.dart`: pass `host: GetIt.instance<HostEnvironment>()`.
- `test/agent_tools_test.dart`: its three `generate` calls pass `host: const MapHostEnvironment({})`.

## Don't

- Don't touch `bin/gen.dart`'s own `ENV` read (D16).
