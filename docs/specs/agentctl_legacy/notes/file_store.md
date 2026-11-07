---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# FileStore

The file port. `IoFileStore` (real disk) and `MemoryFileStore` (tests) implement it.

Where it lives: `tool/agentctl/lib/src/workspace/domain/file_store.dart`; adapters in
`tool/agentctl/lib/src/workspace/data/`.

## Facts

- The root scope registers it; a command resolves `GetIt.instance<FileStore>()`, everything else
  takes it as a parameter or reads `ws.files`.
- `const IoFileStore()` defaults leave every file outside `data/`
  ([[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]]).

## Decisions

D13, D14.
