---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A19
---
# A19 · Given a step in tool/agentctl

Given a step in `tool/agentctl`, when polish `--verify` runs, then it runs `dart analyze --fatal-infos` and `dart test` on the step's named and touched test files only, not the whole suite.
