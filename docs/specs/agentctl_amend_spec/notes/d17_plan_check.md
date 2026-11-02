---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D17
---
# D17 · the plan-check

[[specs/agentctl_amend_spec/notes/plan_checker|PlanChecker]] runs `planIssuesAtBase` in-process, with preflight's done set built from the run's commits. Any issue fails, because preflight left the plan clean. It is a run-scoped class so `PlanAmender`'s tests can mock it. A step with a commit is in the done set, so plan-check does not size it again: the disputed step of a green or check dispute is never re-sized, and the amendment rules hold its `files:` to three themselves (D4). A red dispute's step may have no commit yet and is sized in full. The prompt asks the amender to keep the step within size; a step grown past it simply costs more turns. *(planner)*
