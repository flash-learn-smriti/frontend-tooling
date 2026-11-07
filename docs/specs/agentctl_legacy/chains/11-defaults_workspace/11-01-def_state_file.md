---
id: 11-01
title: "state_file requires its adapters"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.11
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/state_file.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/state_file_test.dart test/orchestrator/fs_failures_test.dart test/orchestrator/clock_sites_test.dart test/gate_cache_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): state files take their adapters"
---
# 11-01 · state_file requires its adapters

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `state_file.dart` (requirement 4).

## Do

- `writeAtomic`, `createTempDir`, `deleteTree`, `appendLine`, `readJson`: `required FileStore files`; `readJson`: `required Clock clock`; drop both `workspace/data/` imports.
- Tests: `state_file_test.dart` (17 calls), `orchestrator/fs_failures_test.dart` (1) and `orchestrator/clock_sites_test.dart` (1) pass the adapters.

## Don't

- Don't change the atomic-write order (temp, flush, rename).
