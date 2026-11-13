---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A1
---
# A1 · the amender is launched

Given the arbiter rules `spec_wrong` in step 01-02 of chain 01 and the step has no `amend` commit, when the phase that disputed acts on the ruling, then [[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]] launches the `plan-amender` role once, through `runFixed` with key `01-02/<phase>/amend`: `01-02/green/amend` for a test dispute, `01-02/red/amend` or `01-02/check/amend` for a gate dispute.

Its brief holds:
- the dispute as fenced JSON;
- the ruling (verdict, authority, reasoning, instructions) as fenced JSON;
- the limits, naming the 40-line cap;
- the disputed step's `stepContext` text (step file, cited decisions and examples, linked notes);
- under `Later steps of the chain`, each later step file of chain 01 by path with its content, and no earlier step.

## Decisions

D2, D3.
