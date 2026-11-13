---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D2
---
# D2 · The note rules decide the exit

`migrate-notes` writes `format: 4`, then judges the result by the [[specs/agentctl_finish/notes/note_rules|note rules]] only: exit 1 while any is left. Every other `plan-check` issue (retired format 1, step sizing, moved `read:` paths, version drift) is counted under `other_issues` and never fails it — a full `plan-check` fails on 14 of the 18 finished specs today. (user)
