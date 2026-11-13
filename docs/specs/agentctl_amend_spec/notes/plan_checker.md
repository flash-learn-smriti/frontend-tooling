---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# PlanChecker

The in-process plan-check the amendment runs after writing its edits: the spec as it now is on disk, judged as preflight judges it.

Where it lives: `tool/agentctl/lib/src/chain/presentation/run/plan_checker.dart`, `PlanChecker` (`@LazySingleton(scope: 'run')`) and the pure `doneSteps`.

## Facts

- `issues()` is `planIssuesAtBase(ws, Plan.load(ws, topic), budgets: budgets, config: configFiles.at(ws.abs('tool/agentctl/config.yaml')), done: doneSteps(plan, chainNumber, commits))`.
- `doneSteps` is every step of a chain numbered below `chainNumber`, plus every non-empty step id of a commit in `commits`: the steps that already ran, which plan-check no longer measures.
- Any issue fails the amendment, since preflight left the plan clean.

## Decisions

D17.
