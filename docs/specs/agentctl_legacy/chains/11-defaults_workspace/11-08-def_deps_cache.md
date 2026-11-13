---
id: 11-08
title: "deps, markResolved and GateCache require their adapters"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/commands/deps.dart
  - tool/agentctl/lib/src/gate_cache.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/deps_test.dart test/orchestrator_units_test.dart test/gate_cache_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): deps and the gate cache take their adapters"
---
# 11-08 · deps, markResolved and GateCache require their adapters

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `deps.dart` or `gate_cache.dart` (requirement 4).

## Do

- `deps.dart`: `deps({required Clock clock, …})`, `markResolved(ws, {required Clock clock})`; drop the `system_clock.dart` import.
- `gate_cache.dart`: `GateCache(dir, chain, {required this.files})`; drop the import.
- Tests: `deps_test.dart` (3), `orchestrator_units_test.dart`'s `markResolved` (1) and `gate_cache_test.dart` (3) pass the adapters.

## Don't

- Don't change the cache key.
