---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A12
---
# A12 · Given AGENT_SELF_HOSTING=1

Given `AGENT_SELF_HOSTING=1`, inside `run.sh` a write to `tool/agentctl/lib/x.dart` succeeds and a write to `tool/check_import_boundaries.sh` fails; without it both fail.
