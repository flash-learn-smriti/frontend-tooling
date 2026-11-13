---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A4
---
# A4 · Given the flag

Given the flag, when a chain run starts and `HEAD`'s `sandbox/run.sh` and `hooks/pre_edit.sh` differ from the merge-base's, then the tooling snapshot holds the merge-base's bytes; without the flag it holds `HEAD`'s.
