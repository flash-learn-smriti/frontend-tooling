---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D17
---
# D17 · Each step proves its move with greps

A step's `verify:`:
- checks that its owner note exists and holds the concept's **signature phrase**;
- checks that the phrase is found in no other current doc (`docs/workflow/*.md` other than `workflow_decisions` and `workflow_sandbox_findings`, plus `docs/guides/planning.md`);
- `! grep`s each stale or restated phrase it removes;
- ends with `just docs-check` and `just plan-check`.

The signature phrase is written verbatim as the step's **Do** gives it. *(planner)*
