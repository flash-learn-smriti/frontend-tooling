---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A29
---
# A29 · a gate dispute is arbitrated

Given the test-writer at red, or the fixer at check, ends with `test_dispute`, when the ladder returns it, then the arbiter rules once, under key `<id>/<phase>/arbiter`, with the dispute and the gate's result from the orchestrator's own run in its brief. The dispute `{gate: <phase>, claim}` and its ruling are appended to the step's `disputes.json` entries and recorded in the ledger. A dispute that would pass `disputes_per_step`, green's test disputes counting, halts before the arbiter. `outside_packages` and the other human-only findings still halt before any fixer.

## Decisions

D19, D20.
