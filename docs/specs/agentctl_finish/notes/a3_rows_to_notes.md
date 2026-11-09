---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A3
---
# A3 · Rows become decision notes

Given `plan.md` holds under its Decisions heading the table header `| # | Topic | Decision |`,
its separator and these rows:

```
| D1 | Scope | Only the command. *(planner)* |
| D2 | Links | Keep [[planning|guide]] and `a\|b`. (user) |
```

when it migrates, then `notes/d1_scope.md` holds the body `Only the command. *(planner)*` and
`notes/d2_links.md` the body ``Keep [[planning|guide]] and `a|b`. (user)``; the header,
separator and rows are replaced by `- [[specs/t/notes/d1_scope|D1 — Scope]]` and
`- [[specs/t/notes/d2_links|D2 — Links]]`; and the frontmatter's `format:` becomes `4`, added
when it is absent.

## Decisions

D7, D8, D9.
