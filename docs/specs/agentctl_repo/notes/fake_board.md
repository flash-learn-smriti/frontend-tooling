---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# FakeBoard

The in-memory board the tests use (`statuses`, `fields`, `events`, …).

Where it lives: `test/_fake_board.dart` today; `tool/agentctl/test/support/fake_board.dart` from 05-06.

## Facts

- Implements `BoardRepositoryInterface` after the flip, same recording fields ([[specs/agentctl_repo/notes/test_support|test support]]).

## Decisions

D13.
