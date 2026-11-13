---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A30
---
# A30 · a spec_wrong gate ruling amends the step and re-runs the gate

Given the check gate reports `outside_files` with a file the step's **Do** forces to change, and the fixer disputes it, when the arbiter rules `spec_wrong`, then the plan-amender adds the file to `files:`, the amend commit lands, and the check gate runs again before any agent; it passes, and the step's done commit follows. At red, cases under `already_passing` that an earlier step built go into `passes_at_red:` and the red gate runs again first. No red-fix runs for a gate dispute.

## Decisions

D19, D21.
