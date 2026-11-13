---
tags:
  - spec-note
topic: agentctl_repo
kind: entity
---
# BoardConfig

The GitHub Projects board's owner, number, field and status names from `config.yaml`.

Where it lives: `tool/agentctl/lib/src/config.dart`, `class BoardConfig`.

## Facts

- `BoardRepository` takes it; each command loads its own, so the entry points build the board adapter (it is not in the [[specs/agentctl_repo/notes/run_scope|run scope]]).
- Typed as a DTO only in the follow-up feature (D2).

## Decisions

D2, D11.
