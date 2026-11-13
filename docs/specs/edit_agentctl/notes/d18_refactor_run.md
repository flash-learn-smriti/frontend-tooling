---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D18
---
# D18 · Refactor run

No red. The implementer may edit, move and split tests: the run sets `AGENT_TDD` for every launch and `pre_edit.sh` lets the implementer edit tests when it is `refactor`; the green gate skips its test-edit check; check skips the red-snapshot drift (A24). *(planner: env var)*
