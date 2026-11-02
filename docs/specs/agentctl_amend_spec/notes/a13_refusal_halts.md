---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A13
---
# A13 · a refusal halts as today

Given any refusal reason `R` of a `spec_wrong` ruling in phase `<phase>` (red, green or check), when [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] acts on it, then `openSpecDefect` opens today's issue with the line `**Not amended:** R`. The run throws `Halt('01-02 <phase>', 'the arbiter ruled the spec wrong; a spec-defect issue is open')`, its details being today's ruling text, a blank line and `Not amended: R`. No red-fix runs and nothing is committed. Called without `notAmended`, `openSpecDefect` renders exactly today's body.

## Decisions

D10, D21.
