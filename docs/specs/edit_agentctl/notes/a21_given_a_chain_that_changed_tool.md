---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A21
---
# A21 · Given a chain that changed tool/agentctl

Given a chain that changed `tool/agentctl`, when the chain gate runs, then it runs `dart analyze --fatal-infos` and the full `dart test` there once, and a failure gets a fixer scoped to `tool/agentctl`; a chain that did not change it skips both.
