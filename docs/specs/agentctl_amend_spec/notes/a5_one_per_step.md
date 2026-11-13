---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A5
---
# A5 · one amendment per step

Given 01-02 already has an `amend` commit `abc12345…`, when the arbiter rules `spec_wrong` again in 01-02, on a test or a gate dispute, then no plan-amender is launched; the spec-defect issue opens with `Not amended: one amendment per step: 01-02 was amended in abc12345`, and the run halts as today. A later step 01-03 that the 01-02 amendment edited can still be amended on its own `spec_wrong`.

## Decisions

D9.
