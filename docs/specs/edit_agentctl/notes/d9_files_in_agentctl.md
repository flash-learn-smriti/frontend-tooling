---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D9
---
# D9 · files: in agentctl

A `tool/agentctl` step's `files:` may name any hand-written non-test file under it (lib, bin, prompts, templates, hooks, sandbox, `config.yaml`, `build.yaml`); check fails an unlisted one. Generated files and `pubspec.yaml` need no listing (A14). *(planner)*
