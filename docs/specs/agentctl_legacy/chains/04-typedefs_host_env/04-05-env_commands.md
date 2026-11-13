---
id: 04-05
title: "check and chain-gate read their flags from HostEnvironment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/commands/check_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/chain_gate_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/presentation/commands/chain_gate_command_test.dart test/core/cli/command_table_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): check and chain-gate read the host environment"
---
# 04-05 · check and chain-gate read their flags from HostEnvironment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Two commands read `AGENT_SELF_HOSTING` and `AGENT_CACHE_DIR` from the container's environment (requirement 5).

## Do

- `check_command.dart`: `selfHosting: GetIt.instance<HostEnvironment>()['AGENT_SELF_HOSTING'] == '1'`; drop `dart:io`.
- `chain_gate_command.dart`: `final cacheDir = GetIt.instance<HostEnvironment>()['AGENT_CACHE_DIR'];`; drop `dart:io`.
- `test/support/command_harness.dart`: the constructor also registers `MapHostEnvironment(const {})` as `HostEnvironment`.

## Don't

- Don't change what either flag means.
