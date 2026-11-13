---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# FakeRunner

The scripted `AgentRunner` the chain tests use (about 130 uses).

Where it lives: `test/run_chain_test.dart` today; `tool/agentctl/test/support/fake_runner.dart` from 06-05.

## Facts

- Moves in 06-05 as `extends Fake implements AgentRunner` returning `Right` ([[specs/agentctl_repo/notes/test_support|test support]]); same handler API.

## Decisions

D13.
