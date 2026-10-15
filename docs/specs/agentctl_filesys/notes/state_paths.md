---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# StatePaths

Machine-local paths of a run under `~/.local/state/agentctl/<topic>`: ledger, `current.json`,
`run.lock`, `halt-NN.json`, `status.json`, briefs, logs (transcripts), tooling, settings,
gate cache, bench, review, disputes.

Where it lives: `tool/agentctl/lib/src/orchestrator/paths.dart`, `class StatePaths`.

## Facts

- Its own filesystem work: `writeBrief` (two `writeAtomic`), `ensure()` (eight `mkdir -p`),
  `resolveFlutterSdk` (`resolveSymbolicLinksSync`), `flutterSdkProblem` (two `existsSync` and
  a create-then-delete writability probe under the SDK cache).
- After 02-01 it carries `final FileStore files` (`StatePaths(dir, {files = const IoFileStore()})`)
  and the helpers go through it; `ensure()` folds each `createDir` with `orThrow()`.
- Registered in the run scope (agentctl_repo D11); unchanged there.

## Decisions

D5.
