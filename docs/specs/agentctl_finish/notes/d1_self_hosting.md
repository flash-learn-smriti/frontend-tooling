---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D1
---
# D1 · Self hosting and the coverage floor

The feature was started without `SELF_HOSTING=1`; the planner added `self_hosting: true` and `coverage_floor: 89.8` (agentctl's line coverage measured on 2026-11-09: 9968 of 11100 lines) to `requirements.md`, and `publish-plan` commits them. Chain 01 is an agent chain on `tool/agentctl`. (user: no objection)
