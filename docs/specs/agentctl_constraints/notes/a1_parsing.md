---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A1
---
# A1 · upgrade: is parsed

Given a step with `packages: [feature_deck]` and `deps: {upgrade: ["collection:^1.19.0"]}`, when `Step.deps` is read, then it is `{feature_deck: PackageDeps(upgrade: ["collection:^1.19.0"])}` with empty `add` and `remove`, the [[specs/agentctl_constraints/notes/package_deps|PackageDeps]] is not empty, and `declaresDeps` is true.

Given a step with `packages: [design, core]` and `deps: {design: {upgrade: ["meta:^1.16.0"]}, core: {add: ["collection:^1.19.0"]}}`, then `deps['design']!.upgrade` is `["meta:^1.16.0"]` and `deps['core']!.upgrade` is empty.

Given a step whose `deps:` has `add:` and `remove:` only, then its `upgrade` is empty.

## Decisions

D2.
