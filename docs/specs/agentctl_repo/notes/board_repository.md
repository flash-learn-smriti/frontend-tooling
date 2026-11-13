---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# BoardRepository

The `data/` implementation of [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]].

Where it lives: `tool/agentctl/lib/src/github/data/repositories/board_repository.dart` (05-04).

## Facts

- `BoardRepository(Workspace ws, BoardConfig config, {InfraRetry? retry})`, through `ghCommand`; built by the entry points (not in the container).

## Decisions

D10, D11.
