---
id: 05-06
title: "Agent env accepts a host environment; sandbox-settings passes it"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/agent_env.dart
  - tool/agentctl/lib/src/agents/presentation/commands/sandbox_settings_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): agent env accepts a host environment"
---
# 05-06 · Agent env accepts a host environment; sandbox-settings passes it

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`agentBaseEnv` and `sandboxLayout` can be given the environment (D14).

## Do

- `agentBaseEnv(String sdk, Map<String, String> common, {HostEnvironment? host})`: block body, `final env = host?.all ?? Platform.environment;` for both reads.
- `sandboxLayout(..., {required ProcessControl control, HostEnvironment? host})`: `home: (host?.all ?? Platform.environment)['HOME']!`.
- `sandbox_settings_command.dart`: `final host = GetIt.instance<HostEnvironment>();`, passed to `resolveFlutterSdk` (with `files: ws.files`) and `sandboxLayout`.

## Don't

- Don't change which variables pass through to agents.
