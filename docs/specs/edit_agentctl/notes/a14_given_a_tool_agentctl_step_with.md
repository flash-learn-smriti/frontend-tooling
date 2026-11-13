---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A14
---
# A14 · Given a tool/agentctl step with files

Given a `tool/agentctl` step with `files: [tool/agentctl/lib/a.dart]`, when its agent also changed `tool/agentctl/config.yaml`, then check fails naming it; with `config.yaml` in `files:` it passes; generated files and `pubspec.yaml` never need listing.
