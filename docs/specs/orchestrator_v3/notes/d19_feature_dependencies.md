---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D19
---
# D19 · Feature dependencies

`depends_on` → GitHub native "blocked by" links. `feature-start` refuses while a blocker is open; `FORCE=1` proceeds and records it in the metadata table; cycles fail before any GitHub call; cross-milestone blockers allowed as `'#<n>'` (A21, A22, A24).
