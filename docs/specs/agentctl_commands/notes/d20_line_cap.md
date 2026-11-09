---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D20
---
# D20 · Line cap

An entry goes in the step its file reaches 400 lines or fewer: `orchestrator_gates` 02-04, `briefs` 03-01, `plan_check` 04-04, `entry` 05-03, `feature` 06-04, `agentctl.dart` 08-06. Moves are ordered for margin: the refactor verdict leaves before the chain gate (02-03, 02-04), `publishPlan` before `featureFinish` (06-04, 06-05). *(planner, plan-critic)* 09-06 moves the allowlist's test cases to their own file and makes `allowlist:` optional; 09-07 (`tdd: none`) deletes that file, `lineCapAllowlist` and the parameter. *(planner)*
