---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A18
---
# A18 · Given a step in tool/agentctl

Given a step in `tool/agentctl`, when the red gate runs, then it runs `dart test --reporter json <files>` in `tool/agentctl` and judges each case as for `flutter test`.
