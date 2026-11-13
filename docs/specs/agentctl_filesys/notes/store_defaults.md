---
tags:
  - spec-note
topic: agentctl_filesys
kind: rule
---
# Store defaults

How legacy code gets a [[specs/agentctl_filesys/notes/file_store|FileStore]] (or a `Clock`,
`LockStore`) without the container.

## Facts

- A function or class that has a `Workspace` uses `ws.files` (`Workspace` carries
  `final FileStore files`, default `const IoFileStore()`).
- One that doesn't (state-dir code: `StatePaths`, `Ledger`, `InProgress`, `HaltRecord`,
  `StatusFile`, `readJson`, `writeAtomic`, `appendLine`, `RunLock`, `ClaudeCli`, `ghCommand`,
  `probeContext`) takes `{FileStore files = const IoFileStore()}` as a named parameter or
  constructor field; same for `{Clock clock = const SystemClock()}` and
  `{LockStore locks = const IoLockStore()}`.
- `importIssues` forbids a non-domain import across areas, so such a default can only be
  written in `lib/src/workspace/**` or a legacy file (`commands/`, `orchestrator/`, the files
  directly under `lib/src/`, `lib/agentctl.dart`). An area file outside `workspace` takes the
  interface with no default.
- A call site folds: `ws.files.read(path).orThrow()`; a site that today catches a
  `FileSystemException` matches the `Left` instead (`fold`/`getOrElse`) and keeps its text.
- An area data file outside `workspace/` cannot write the default: `ClaudeCli`
  (`agents/data`) takes `required FileStore files`, passed `ws.files` by its two construction
  sites (`entry.dart`, `lib/agentctl.dart`); `ghCommand` (`github/data`) calls the legacy
  helpers `createTempDir(prefix)`/`deleteTree(path)` of `state_file.dart`, which carry the
  default, so its six adapter callers don't change.
- `const IoFileStore()`, `const IoLockStore()` and `ConfigRepository(path)` are not in
  `constructedOnlyInData`; `agentctl_commands` injects them later.

## Decisions

D5, D6, D18.
