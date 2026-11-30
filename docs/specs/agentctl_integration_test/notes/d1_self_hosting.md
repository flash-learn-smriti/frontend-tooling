---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D1
---
# D1 · Self hosting is on

The feature changes `tool/agentctl`, so `requirements.md` carries `self_hosting: true` and a measured `coverage_floor:`; feature-start had run without `SELF_HOSTING=1`, so the planner added both. Agent chains 02–05 name `packages: [tool/agentctl]`; everything they change reaches a run only once merged into `dev` (trusted root). (user)
