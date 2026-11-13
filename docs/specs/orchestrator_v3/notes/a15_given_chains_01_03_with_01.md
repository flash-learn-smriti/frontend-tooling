---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A15
---
# A15 · Given chains 01–03 with 01 ready

Given chains 01–03 with 01 ready, when `feature-run` runs, then it runs 02 then 03; if 02 halts, 03 never starts and the exit code is non-zero; re-running resumes 02 at its unfinished phase.
