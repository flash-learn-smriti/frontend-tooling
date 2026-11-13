---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A10
---
# A10 · The closing check

Given the files are written, when `migrate-notes t` ends, then it runs the note rules on the
result: it exits 0 when they pass, else 1 with each of them under `issues`; `other_issues` counts
the remaining `plan-check` issues, which never fail it; `changed` lists every written path,
repository-relative and sorted. Given a step of `t` cites a foreign `A12` that no example
declares, then it exits 1 with that `cites A12` issue.

## Decisions

D2, D12.
