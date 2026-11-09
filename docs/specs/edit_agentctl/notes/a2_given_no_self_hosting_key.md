---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A2
---
# A2 · Given no self_hosting key

Given no `self_hosting` key, when plan-check runs an agent step with `packages: [tool/agentctl]`, then it reports `tool/agentctl needs self_hosting: true`; a `runner: human` step naming `tool/agentctl` still passes.
