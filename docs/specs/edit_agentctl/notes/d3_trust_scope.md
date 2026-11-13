---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D3
---
# D3 · Trust scope

Under the flag everything a run executes or reads from `tool/agentctl` comes from the merge-base of `HEAD` with `origin/dev`: the orchestrator process, the gate binary, `run.sh`, the hooks, prompts, templates and `config.yaml` (A4–A7).
