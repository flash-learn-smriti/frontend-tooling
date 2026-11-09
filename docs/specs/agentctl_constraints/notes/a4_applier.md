---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A4
---
# A4 · the applier sends upgrades in the one pub add

Given `packages/demo/pubspec.yaml` with `equatable: ^2.0.0` and `path: ^1.8.0` under `dependencies` and `args: ^2.4.0` under `dev_dependencies`, and a step with `remove: [equatable]`, `add: ["collection:^1.19.0"]`, `upgrade: ["path:^1.9.0", "args:^2.5.0"]`, when [[specs/agentctl_constraints/notes/deps_applier|DepsApplier]] applies it, then exactly two calls run in `packages/demo`: `pub remove equatable`, then `pub add path:^1.9.0 dev:args:^2.5.0 collection:^1.19.0`.

Given a step with only `upgrade: ["path:^1.9.0"]`, then exactly one call runs: `pub add path:^1.9.0`.

## Decisions

D2, D3.
