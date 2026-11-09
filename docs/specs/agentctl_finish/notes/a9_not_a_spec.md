---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A9
---
# A9 · Not a spec

Given `docs/specs/t/` has no `plan.md` (`orchestrator_v4`), when `migrate-notes t` runs, then it
exits 2 with `docs/specs/t is not a spec: no plan.md` before GitHub is asked; with a `plan.md`
but no `requirements.md`, `docs/specs/t is not a spec: no requirements.md`.

## Decisions

D11.
