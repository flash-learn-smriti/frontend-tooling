---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A9
---
# A9 · Given the flag

Given the flag, when preflight changes the merge-base's `tool/agentctl` tree, then the run exits 75; when only `HEAD`'s `tool/agentctl` changes (a lower chain merged up), it continues.
