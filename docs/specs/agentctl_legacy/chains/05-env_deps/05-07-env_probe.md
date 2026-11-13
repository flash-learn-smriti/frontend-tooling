---
id: 05-07
title: "probe-context takes the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D23]
read: []
files:
  - tool/agentctl/lib/src/commands/probe_context.dart
  - tool/agentctl/lib/src/agents/presentation/commands/probe_context_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/probe_context_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): probe-context takes the host environment"
---
# 05-07 · probe-context takes the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`probeContext` hands the environment to the SDK, sandbox and agent-env helpers (requirement 5).

## Do

- `probe_context.dart`: `probeContext` takes `required HostEnvironment host`, passed to `resolveFlutterSdk` (with its `files`), `sandboxLayout` and `agentBaseEnv`.
- `probe_context_command.dart`: `host: GetIt.instance<HostEnvironment>()`.

## Don't

- Don't touch its other adapters (12-03).
