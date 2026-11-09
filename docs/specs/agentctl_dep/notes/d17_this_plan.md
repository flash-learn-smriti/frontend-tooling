---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D17
---
# D17 · This plan

Format 3 with `version:` on each chain's first step and a Versions table, plus a Do bullet that bumps `tool/agentctl` by hand, because the trusted root still runs today's hooks and prompts. No step declares `deps:`. Chain 05's bump (05-01) is there to exercise `step-deps` on a real step (A18). *(planner)*
