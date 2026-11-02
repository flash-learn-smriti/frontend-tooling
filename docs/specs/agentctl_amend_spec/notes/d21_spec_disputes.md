---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D21
---
# D21 · one place acts on spec_wrong

[[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] is the only code that opens an amendment's issue or throws its halt, for green, red and check alike: the one-per-step rule, propose, apply, the `amendment` stored in the dispute entry, the amended issue, or the spec-defect issue and today's halt at `<id> <phase>`. A red or check halt stays `overridable` and `deferrable`, as the two-disputes halt it replaces was; a green one stays neither. Each phase does only what follows: green's red-fix, red's and check's gate-first climb. *(planner)*
