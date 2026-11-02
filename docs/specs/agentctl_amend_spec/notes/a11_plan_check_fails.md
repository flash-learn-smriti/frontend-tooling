---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A11
---
# A11 · a failed plan-check restores the files

Given edits that break no limit, when `PlanChecker.issues()` returns issues after the write, then:
- every edited file holds its old content again;
- no commit was made;
- the result is `Left` of `plan-check failed after the amendment: ` followed by the first five issues joined with `; `.

For [[specs/agentctl_amend_spec/notes/plan_checker|PlanChecker]] itself: a clean format-2 plan gives no issue, and a step file without `## Do` gives the step issue.

## Decisions

D17.
