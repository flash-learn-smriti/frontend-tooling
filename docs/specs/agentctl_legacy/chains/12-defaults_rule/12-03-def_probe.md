---
id: 12-03
title: "probe-context takes its adapters from its command"
packages: [tool/agentctl]
tdd: refactor
decisions: [D23]
read: []
files:
  - tool/agentctl/lib/src/commands/probe_context.dart
  - tool/agentctl/lib/src/agents/presentation/commands/probe_context_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/probe_context_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): probe-context takes its adapters"
---
# 12-03 · probe-context takes its adapters from its command

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/file_store|FileStore]].

## Goal

`probe_context.dart` builds no adapter and imports no `data/` file, so it can move to `agents/presentation` (requirement 4).

## Do

- `probeContext`: the runner parameter becomes `required AgentRunnerFor runnerFor`; add `required FileStore files` (no default), `required ProcessControl control`, `required ConfigRepositoryInterface config`; pass `control` to `sandboxLayout` and read `config.budgets().orThrow()` where it built a `ConfigRepository`.
- Import `agents/domain/agent_runner.dart`, `agents/domain/stream_parser.dart` and the domain ports; drop every `data/` import.
- `probe_context_command.dart`: resolve each from `GetIt.instance`.

## Don't

- Don't change the probe's table.
