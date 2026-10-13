---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# BoardRepositoryInterface

The GitHub Projects board as `Either<Failure, T>`: the twin of today's `Board`
(`lib/src/orchestrator/board.dart`), with `ensureReady`, `status`, `setStatus`, `setFields`,
`startDate`, `priority` and the same parameters.

Where it lives:
`tool/agentctl/lib/src/github/domain/repositories/board_repository_interface.dart`;
`BoardRepository` in `tool/agentctl/lib/src/github/data/repositories/`.

## Facts

- `BoardRepository(Workspace ws, BoardConfig config, {InfraRetry? retry})` (null: no retry, as
  `GhBoard` today), not in the container (each command loads its own config), replaces `GhBoard` with the same GraphQL and REST
  calls, through `ghCommand` (05-04). The entry points build it (07-07).
- After the flip (05-06), `typedef Board = BoardRepositoryInterface;` (`ponytail:`); `GhBoard` is a
  constructor shim until 07-08; `FakeBoard` implements the interface.
- `BoardStatus` and `BoardConfig` stay in `lib/src/config.dart` (the follow-up feature types
  the config).

## Decisions

D3, D8, D9, D10.
