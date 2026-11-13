---
tags:
  - spec-note
topic: agentctl_dep
kind: entity
---
# PackageDeps

One package's `deps:`: the raw `add:` and `remove:` strings of a step.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/package_deps.dart`, freezed
`PackageDeps({@Default([]) List<String> add, @Default([]) List<String> remove})` with
`isEmpty` (both lists empty).

## Facts

- `Step.deps` (`Map<String, PackageDeps>`): a one-package step's top-level `add:`/`remove:`
  keyed by its package; a multi-package step's map keyed by package, each value read the same
  way; `{}` otherwise. Other keys are ignored here and reported by the shape rule.
- `Step.versions` (`Map<String, String>`): a one-package step's scalar `version:` keyed by its
  package; a map's scalar entries as they are (any package count); `{}` for a scalar on a
  multi-package step or no key.
- `Step.declaresDeps`: `versions` is not empty or some `PackageDeps` is not empty — what the
  deps phase and `step-deps` act on.

## Decisions

D10.
