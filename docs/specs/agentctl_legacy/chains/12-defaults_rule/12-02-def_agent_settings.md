---
id: 12-02
title: "Agent settings require their file store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/agent_env.dart
  - tool/agentctl/lib/src/agents/presentation/commands/sandbox_settings_command.dart
  - tool/agentctl/lib/src/orchestrator/agent_settings.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): agent settings take their file store"
---
# 12-02 · Agent settings require their file store

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `agent_settings.dart` (requirement 4).

## Do

- `agent_env.dart`: `listSdkEntries(sdk, files: ws.files)`; `writeSettings` passes its `files` to `agentSettings`.
- `sandbox_settings_command.dart`: `agentSettings(..., files: ws.files)`.
- `agent_settings.dart`: `files` required on `listSdkEntries` and `agentSettings`; drop the import.
- `test/orchestrator_units_test.dart`: its twelve `agentSettings(` calls pass `files:`.

## Don't

- Don't change a generated setting.
