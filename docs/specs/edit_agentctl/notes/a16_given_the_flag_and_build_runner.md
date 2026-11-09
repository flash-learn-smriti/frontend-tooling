---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A16
---
# A16 · Given the flag and build_runner in

Given the flag and `build_runner` in `tool/agentctl/pubspec.yaml`, when an agent phase that changed `tool/agentctl` ends, then the orchestrator runs `dart run build_runner build -d` in `tool/agentctl` and the generated files are in that phase commit; without `build_runner`, or when this phase changed nothing there, no codegen runs.
