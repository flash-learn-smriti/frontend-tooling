---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D16
---
# D16 · The code decides what is true

Where a doc and the code disagree, the note states what the code does, citing the symbol. Code behaviour that looks wrong is described as it is, and listed under the plan's **Follow-ups**, not fixed here. Examples: `planIssues` accepting any format ≥ 4, `_namesNoTestFile` accepting any `.dart` argument, `plan-check` not requiring `exemplar:`. *(planner)*
