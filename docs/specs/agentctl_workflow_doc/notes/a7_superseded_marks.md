---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A7
---
# A7 · Outdated decisions are marked, not rewritten

Given step 02-05's edits, before committing, when `git diff HEAD -- docs/workflow/workflow_decisions.md` is read, then:
- every removed and every added line is a status line (`*U · accepted · …*`);
- each added status line reads `superseded by [[…]]` or `revised by [[…]]`;
- the set of `## W<n>:` headings is unchanged;
- W58 is among those marked (revised by `workflow_self_hosting`).

## Decisions

D5.
