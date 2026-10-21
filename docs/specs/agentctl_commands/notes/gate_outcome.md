---
tags:
  - spec-note
topic: agentctl_commands
kind: entity
---
# GateOutcome

The chain side's reading of one gate run: exit code, the decoded last JSON line, raw output.

Where it lives: `lib/src/orchestrator/gate_runner.dart`, beside `Gates` and `SandboxedGates`.

## Facts

- A plain mutable class: the ladder writes `agent_budget`, `agent_blocked` and the dispute key
  into its `json`, `GateRunner` sets `evidence`, and `feedback` removes `gate`.
- Not changed by this feature (D7, D25): not freezed, not moved. `failuresSection`
  (`agents/domain/brief_fragments.dart` from 03-02) keeps reading it.
- Not the same type as [[specs/agentctl_commands/notes/gate_result|GateResult]], the verdict a
  gate command prints.

## Decisions

D7, D25
