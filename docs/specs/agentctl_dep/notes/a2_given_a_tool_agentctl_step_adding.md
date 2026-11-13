---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A2
---
# A2 · Given a tool/agentctl step adding pub_semver:2.2.0

Given a `tool/agentctl` step adding `pub_semver:^2.2.0`, when the deps phase runs, then
it runs `dart pub add pub_semver:^2.2.0` in `tool/agentctl` (no Flutter SDK dependency there).
