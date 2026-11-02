---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# SpecDisputes

The run collaborator that acts on a `spec_wrong` ruling of any phase: it amends the step, or opens the spec-defect issue and halts as today.

Where it lives: `tool/agentctl/lib/src/chain/presentation/phases/spec_disputes.dart`, `SpecDisputes` (`@LazySingleton(scope: 'run')`); tests in `tool/agentctl/test/chain/presentation/phases/spec_disputes_test.dart`.

## Facts

- `amend(s, dispute, verdict, phase:)` runs steps 1–7 of the [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] through [[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]] and returns the step's last dispute entry with its `amendment`.
- A refusal, the one-per-step rule included, opens the spec-defect issue with `notAmended` ([[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]]) and throws `Halt('<id> <phase>', 'the arbiter ruled the spec wrong; a spec-defect issue is open')`.
- Its constructor takes `ctx`, `store`, `amender`, `issues` and `records`.

## Decisions

D9, D10, D21.
