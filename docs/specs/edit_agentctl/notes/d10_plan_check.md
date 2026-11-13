---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D10
---
# D10 · plan-check

An agent step on `tool/agentctl` needs the flag (A1, A2). Its `verify:` must name test files: `dart test` without a `_test.dart` argument and `just agentctl-test` are whole-suite commands and rejected (A22).
