---
tags:
  - spec-note
topic: agentctl_constraints
kind: component
---
# DepsApplier

Applies a step's `deps:` and `version:` to the worktree and commits nothing; used by the deps phase, `step-deps` and the plan-amender.

Where it lives: `tool/agentctl/lib/src/chain/presentation/run/deps_applier.dart`, `Future<Either<Failure, Unit>> apply(Step step)`.

## Facts

- Per package, in order: one `pub remove <names>` (when any), one `pub add <descriptors>` (when any), then the `version:` line. The add call carries the upgrade descriptors first, in `upgrade:` order, then the add descriptors (`DepEntry.descriptor`).
- An upgrade descriptor is `dev:<name>:<constraint>` when the package's current pubspec lists the name under `dev_dependencies`, else `<name>:<constraint>`.
- Tool: `flutter` when `usesFlutter(ws, dir)`, else `dart`; PATH starts with the SDK's `bin` when `sdk` is set.
- A failing call puts back every snapshotted pubspec and the root `pubspec.lock`. Today it returns `Failure.gate('<tool> pub <verb> failed in <dir>:\n<tail 15>', isTransient: transientText(output))`.
- New: when [[specs/agentctl_constraints/notes/conflict_report|solveConflict]] is non-null for that call, it returns `Failure.gate('<tool> pub <verb> failed in <dir>: <conflict report>', isTransient: false)`.

## Decisions

D3, D4, D9.
