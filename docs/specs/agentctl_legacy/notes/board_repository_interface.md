---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# BoardRepositoryInterface

The project-board port every caller names once the `Board` typedef is gone.

Where it lives: `tool/agentctl/lib/src/github/domain/repositories/board_repository_interface.dart`.

## Facts

- A file that named `Board` imports this file instead of `orchestrator/board.dart`.
- `chain/domain/entities/run_context.dart` is freezed: its part regenerates when the type changes.
- `test/support/fake_board.dart` already implements it.

## Decisions

D16.
