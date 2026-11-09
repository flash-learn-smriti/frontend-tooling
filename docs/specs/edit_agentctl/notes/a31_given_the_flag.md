---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A31
---
# A31 · Given the flag

Given the flag, when the check gate runs, then `forbid_global` comes from the trusted root's `config.yaml` and `forbid:` patterns apply to every added non-test line under `tool/agentctl` (hooks, prompts, config included); a missing trusted config fails the gate.
