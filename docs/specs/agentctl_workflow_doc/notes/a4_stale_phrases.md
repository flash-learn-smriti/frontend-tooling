---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A4
---
# A4 · No stale claim survives

Given the feature finished, when `docs/guides/planning.md` and `docs/workflow/*.md` other than `workflow_decisions.md` are grepped, then none of these is found:
- `lib/src/orchestrator`
- `lib/src/commands/`
- ``Agents can never write `tool/` ``
- `no chain can write`
- `read-only to agents`
- `about 35`
- `Second test dispute`
- `Opus review at chain end`
- `findings 1–25`
- `## Plan format changes`
- `Haiku scribe`
- `Stop hook: planned tests must pass`
- `the implementer never touches tests`
- `It can't edit tests`

`workflow_sandbox_findings.md` is checked for the first two only.

## Decisions

D7, D16.
