---
tags:
  - spec-note
topic: agentctl_dep
kind: component
---
# DepsApplier

Applies a step's `deps:` and `version:` to the worktree; commits and resolves nothing.

Where it lives: `tool/agentctl/lib/src/chain/presentation/run/deps_applier.dart`,
`DepsApplier(Workspace ws, {String? sdk})` with
`Future<Either<Failure, Unit>> apply(Step step)`. Not registered in the container: the deps
phase and `stepDeps` construct it.

## Facts

- Per package in `step.packages` order, with `dir = ws.packageDir(pkg)` and
  `tool = usesFlutter(ws, dir) ? 'flutter' : 'dart'`:
  1. `remove:` non-empty → `ws.runWithEnv(tool, ['pub', 'remove', ...names], cwd: <abs dir>, env:)`
  2. `add:` non-empty → `[... 'pub', 'add', ...descriptors]` (one call, `DepEntry.descriptor`
     of each entry, in order)
  3. `version:` set → replace the line matching `^version:.*$` (multi-line) with
     `version: <v>`; every other byte stays.
- `env` is `{'PATH': '<sdk>/bin:<PATH>'}` when `sdk` is set, `{}` otherwise (as `deps()` does).
- Before the first pub call it reads every touched `pubspec.yaml` and the root `pubspec.lock`
  (when present) through `ws.files`; when a pub call fails it writes them back unchanged and
  returns `Failure.gate('<tool> pub <add|remove> failed in <dir>:\n<last 15 lines>', isTransient: transientText(output))`
  (`transientText` in `lib/src/orchestrator/retry.dart`). Nothing after the failing call runs.
- A step with no declarations: `Right(unit)`, no call.
- A declared package with no `ws.packageDir`: `Left(Failure.gate('no package <pkg>'))` before any
  call (a new package is scaffolded in a human step, D23).

## Decisions

D8, D11, D20.
