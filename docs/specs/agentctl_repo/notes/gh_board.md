---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GhBoard

Today's `gh`-backed `Board` implementation (GraphQL and REST).

Where it lives: `tool/agentctl/lib/src/orchestrator/board.dart`, `class GhBoard implements Board`.

## Facts

- Its logic moves to `BoardRepository` (05-04, [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]]); a constructor shim from 05-06; deleted in 07-08.
- Built at seven sites in `lib/agentctl.dart` and one in `entry.dart` until 07-07, which builds `BoardRepository` there.

## Decisions

D10.
