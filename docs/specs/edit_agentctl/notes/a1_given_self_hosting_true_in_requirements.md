---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A1
---
# A1 · Given self_hosting: true in requirements.md

Given `self_hosting: true` in requirements.md, when plan-check runs an agent step with `packages: [tool/agentctl]`, then it reports no issue about the package.
