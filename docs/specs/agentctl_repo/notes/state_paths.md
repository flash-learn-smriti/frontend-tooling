---
tags:
  - spec-note
topic: agentctl_repo
kind: entity
---
# StatePaths

Machine-local paths of a run: ledger, briefs, transcripts, the tooling snapshot (`runSh`).

Where it lives: `tool/agentctl/lib/src/orchestrator/paths.dart`, `class StatePaths`.

## Facts

- Registered in the [[specs/agentctl_repo/notes/run_scope|run scope]]; `RunShLauncher` reads `paths.runSh`.
- Unchanged by this feature.

## Decisions

D11.
