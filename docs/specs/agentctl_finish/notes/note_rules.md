---
tags:
  - spec-note
topic: agentctl_finish
kind: term
---
# note rules

The part of `plan-check` that format 4 adds: `format4Issues(Workspace ws, Plan plan)` in
`tool/agentctl/lib/src/plan/domain/format4_rules.dart` — note frontmatter, ids, links, copied
lines and the two old inline forms. `migrate-notes` passes or fails on these alone; it calls
`format4Issues` on a `Plan.load` of the written result.

## Decisions

D2.
