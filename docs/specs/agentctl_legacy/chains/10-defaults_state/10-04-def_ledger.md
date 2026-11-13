---
id: 10-04
title: "Ledger and InProgress require their adapters"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/chain_gate.dart
  - tool/agentctl/lib/src/chain/presentation/agents/agent_launcher.dart
  - tool/agentctl/lib/src/orchestrator/ledger.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/state_file_test.dart test/orchestrator/clock_sites_test.dart test/run_notes_test.dart test/secrets_test.dart test/core/di/run_scope_test.dart test/chain/presentation/gates/chain_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the ledger takes its adapters"
---
# 10-04 · Ledger and InProgress require their adapters

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `ledger.dart` (requirement 4).

## Do

- `chain_gate.dart`: `clock: support.clock`; `agent_launcher.dart`: `clock: clock`.
- `ledger.dart`: `Ledger({required this.files, required this.clock})`; `InProgress.load` and `refresh` require both; `save` and `clear` require `files`; drop both `workspace/data/` imports.
- Tests: `Ledger(` (8), `InProgress.load` (9), `refresh` (5) and `save` (3) calls pass the adapters the test already uses.

## Don't

- Don't change a ledger row's JSON.
