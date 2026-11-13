---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D4
---
# D4 · Two vertical human chains

Chain 01 has one step per concept: it writes the concept note and, in the same commit, replaces every restatement of that concept elsewhere with a link, so the diff shows each fact moving to one home. Chain 02 does the hub and narrative notes, the history notes, `tool/agentctl/AGENTS.md`, and the stale text outside `docs/`. Every step is `runner: human`, `tdd: none`, `packages: [tool/agentctl]`: `docs/` stays protected even under self hosting, and no Dart behaviour changes. (user)
