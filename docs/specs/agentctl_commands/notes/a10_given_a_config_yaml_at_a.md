---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A10
---
# A10 · Given a config.yaml at a path

Given a `config.yaml` at a path, when `ConfigFiles.at(path)` reads it, then
budgets, ladder, board and `forbid_global` equal `ConfigRepository(path)`'s; a missing file
gives the same defaults and unparsable YAML the same `Failure`.
