---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A15
---
# A15 · amended deps are applied before the amend commit

Given an amendment adding `collection:^1.19.0` to the disputed step's `deps: add:`, when it is applied, then:
- `pub add collection:^1.19.0` runs in the step's package and nothing else is added or removed;
- `dependencies.resolve` runs;
- a commit `build(demo): 01-02 amended deps` with `Phase: deps` stages only the pubspecs and `pubspec.lock`;
- then the `amend` commit stages only the step file.

When `pub add` fails, the step file is written back, no commit is made, and the result is `Left` starting `the amended deps: could not be applied: `.

## Decisions

D7, D8.
