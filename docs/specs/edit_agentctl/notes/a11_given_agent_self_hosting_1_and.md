---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A11
---
# A11 · Given AGENT_SELF_HOSTING=1 and AGENT_PACKAGES=tool/agentctl

Given `AGENT_SELF_HOSTING=1` and `AGENT_PACKAGES=tool/agentctl`, when an agent edits `tool/agentctl/lib/x.dart`, then `pre_edit.sh` allows it; `tool/setup/x.sh` and `justfile` are denied; without the variable `tool/agentctl/lib/x.dart` is denied.
