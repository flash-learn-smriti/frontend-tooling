---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# GateDisputes

The run collaborator that settles a `test_dispute` the red ladder's test-writer or the check ladder's fixer ends with: an arbiter ruling from the spec and the gate's own result, then an amendment or a ruling for the next climb.

Where it lives: `tool/agentctl/lib/src/chain/presentation/phases/gate_disputes.dart`, `GateDisputes` (`@LazySingleton(scope: 'run')`); tests in `tool/agentctl/test/chain/presentation/phases/gate_disputes_test.dart`.

## Facts

- `settle(s, r, phase:, gate:)` returns null after an amendment, so the phase's ladder climbs again gate first, or the ruling text the next climb's brief holds under `Arbiter ruling on your gate dispute`.
- The dispute it saves is `{gate: <phase>, claim: <summary and notes>}`, appended to the step's `disputes.json` entries with its `ruling`; `disputes_per_step` counts test and gate disputes together.
- `Arbiter.arbitrateGate` runs the gate under `<id>/<phase>/arbiter` and launches the arbiter under the same key.
- A `spec_wrong` ruling goes to [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] for the phase.
- Its constructor takes `ctx`, `store`, `arbiter`, `specDisputes`, `records` and `ledger`.

## Decisions

D19, D20, D21.
