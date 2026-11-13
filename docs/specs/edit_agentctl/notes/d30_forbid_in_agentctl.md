---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D30
---
# D30 · Forbid in agentctl

Under the flag `forbid:` and `forbid_global` apply to every added non-test line under `tool/agentctl`, not only `lib/`; the check gate reads `forbid_global` from the trusted `config.yaml` that `snapshotTooling` copies into the read-only bin dir; missing → the gate fails (A31). *(planner, plan-critic)*
