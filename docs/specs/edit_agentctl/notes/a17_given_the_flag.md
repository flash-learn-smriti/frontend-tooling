---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A17
---
# A17 · Given the flag

Given the flag, when the orchestrator runs agentctl codegen, then it runs through the tooling snapshot's `run.sh` with `AGENT_SELF_HOSTING=1` (gate sandbox, no network), never directly on the host.
