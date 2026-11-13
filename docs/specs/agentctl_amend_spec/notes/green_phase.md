---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# GreenPhase

The green phase of a step: the implementer's ladder, and every test dispute arbitrated and acted on.

Where it lives: `tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart`, `GreenPhase.run`; tests in `tool/agentctl/test/chain/presentation/phases/green_phase_test.dart`.

## Facts

- The ruling switch: `spec_wrong` goes to [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]], which amends ([[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]]) or halts, then a red-fix; `test_wrong` runs `redFix`; anything else continues with the ruling.
- The local `s` is replaced by the reloaded step after an amendment, so red-fix and every later climb see the amended file.
- It is 260 lines; the 400-line cap holds while the issue code lives in [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]] and the amendment in SpecDisputes.
- On resume it seeds its ruling from the step's last dispute entry that names no `gate`.

## Decisions

D6, D12, D13, D21.
