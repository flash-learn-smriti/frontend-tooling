---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# AgentctlConfig

The board config plus `steps_per_day`: what the GitHub-facing commands need.

Where it lives: after 05-05 `tool/agentctl/lib/src/chain/domain/entities/agentctl_config.dart`
(freezed `AgentctlConfig({required BoardConfig board, required int stepsPerDay})`), with
`parseAgentctlConfig(Object? root)`; exported from `config.dart`.

## Facts

- Every key is required: `board.owner` (stringified), `board.number` (int), the six
  `board.fields.*`, the six `board.statuses.*`, `steps_per_day`; a missing one is
  `missing $dotted`. A wrong type is a `TypeError` today and stays one (not a planned text).
- `ConfigRepository.board()` is `Right(null)` when the file is absent.

## Decisions

D16.
