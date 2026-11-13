---
tags:
  - spec-note
topic: agentctl_constraints
kind: entity
---
# PackageDeps

One package's `deps:` of a step: the raw `add:`, `remove:` and (new) `upgrade:` strings.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/package_deps.dart` (freezed), read by `Step.deps` / `_packageDeps` in `entities/step.dart`.

## Facts

- New field `@Default([]) List<String> upgrade`; `isEmpty` is true only when all three lists are empty, so `Step.declaresDeps` (used by the deps phase, `step-deps` and `RunAccess.nextUnit`) sees an upgrade-only step.
- `_packageDeps` reads `m['upgrade']` like `add` and `remove`: a List, each element as `'$e'`.
- Regenerate after the change: `dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root.

## Decisions

D2.
