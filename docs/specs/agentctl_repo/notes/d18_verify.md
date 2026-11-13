---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D18
---
# D18 · Verify

A refactor step's `verify:` is `dart analyze --fatal-infos` plus up to five small direct test importers; check runs the rest; `run_chain_test.dart` is never in `verify:`. *(planner)*
