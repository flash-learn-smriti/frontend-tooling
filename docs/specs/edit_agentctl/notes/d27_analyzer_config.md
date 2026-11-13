---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D27
---
# D27 · Analyzer config

`tool/agentctl/analysis_options.yaml` stays protected under the flag: `pre_edit.sh` checks it before the agentctl arm, `protectedChanges` filters `tool/agentctl/**` in Dart except it, `run.sh` ro-binds it inside the read-write `tool/agentctl` (A8). *(planner, plan-critic)*
