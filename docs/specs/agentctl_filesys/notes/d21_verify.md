---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D21
---
# D21 · Verify

A refactor step's `verify:` is `dart analyze --fatal-infos` plus up to five small direct test importers; check runs the rest; `run_chain_test.dart` never ([[specs/agentctl_filesys/notes/refactor_verify|refactor verify]]). *(planner)*
