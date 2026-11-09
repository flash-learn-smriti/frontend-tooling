---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A10
---
# A10 · Given the flag

Given the flag, then the agent settings deny writes to every entry of `tool/` except `tool/agentctl` (and to every other protected path); without the flag `tool` is denied whole.
