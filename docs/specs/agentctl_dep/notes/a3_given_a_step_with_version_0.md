---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A3
---
# A3 · Given a step with version: 0.2.0

Given a step with `version: 0.2.0` and no `deps:`, when the deps phase runs, then only
the pubspec's `version:` line changes (`version: 0.2.0`, every other byte the same) and it is
committed with `Agent-Phase: deps`.
