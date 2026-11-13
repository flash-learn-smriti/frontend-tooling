---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A7
---
# A7 · A conflict writes nothing

Given an existing note already declares an id being migrated, or a target note file exists with
other content, when `migrate-notes` runs, then it exits 2 naming that file and writes no file.
Given a target note file exists with exactly the content it would write, then it is not a
conflict and is not listed as changed.

## Decisions

D10.
