---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A23
---
# A23 · Given self_hosting: true and a step

Given `self_hosting: true` and a step on `tool/agentctl`, when the chain runs, then the
step goes red, green, polish and check and commits its `tool/agentctl` files.
