---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D2
---
# D2 · planning.md owns the plan, the notes own the run

`docs/guides/planning.md` owns what a plan *says*: the spec folder, every frontmatter key and its grammar, the step-size limits, the Versions table, and the planning rules for human chains and self hosting. A [[specs/agentctl_workflow_doc/notes/concept_note|concept note]] owns what the run *does*. Every other doc links the owner instead of restating it. `planning.md` keeps all its current headings, because the plan-feature skill and `feature_runbook` link them and 25 finished specs link the file. Its *A chain run*, *Rules every agent runs under* and *Halts, resuming, rolling back* sections shrink to a few lines of links. (user: no objection)
