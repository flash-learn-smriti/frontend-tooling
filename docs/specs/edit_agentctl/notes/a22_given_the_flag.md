---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A22
---
# A22 · Given the flag

Given the flag, when plan-check reads an agent step's `verify:` in `tool/agentctl`, then `cd tool/agentctl && dart test` without a file and `just agentctl-test` are rejected, and `cd tool/agentctl && dart test test/x_test.dart` passes.
