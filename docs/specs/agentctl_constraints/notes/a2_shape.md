---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A2
---
# A2 · plan-check checks the shape of upgrade:

Rules: [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]]. Workspace packages `design` and `fuzz_support`; every message below is one issue, compared with `contains`.

- Given `deps: {add: ["collection:^1.19.0"], remove: [equatable], upgrade: ["path:^1.9.0", "meta:>=1.15.0 <2.0.0"]}`, then there is no issue.
- `upgrade: ["dev:path:^1.9.0"]` → `deps: upgrade: takes no dev: prefix ("dev:path:^1.9.0")`.
- `upgrade: [path]` → `deps: upgrade: path needs a version constraint`; `upgrade: ["path:any"]` gives the same.
- `upgrade: ["path:{git: x}"]` → `deps: upgrade: "path:{git: x}" is not name:constraint with a pub.dev version constraint`.
- `upgrade: ["flutter_test:^1.0.0"]` → `deps: flutter_test is a Flutter SDK package`.
- `upgrade: ["design:^7.0.0"]` → `deps: upgrade: design is a workspace package`.
- `add: ["path:^1.9.0"]` with `upgrade: ["path:^1.9.1"]` → `deps: path is in both upgrade: and add:`; `remove: [path]` with `upgrade: ["path:^1.9.1"]` → `deps: path is in both upgrade: and remove:`.
- `deps: {pin: [collection], remove: ["equatable:^2.0.0"]}` → `deps: only add:, remove: and upgrade: lists of strings (found pin)` and `deps: remove: takes bare package names ("equatable:^2.0.0")`.

Checks apply in this order per entry, first match only: `dev:` prefix, parse, Flutter SDK, workspace, constraint.

## Decisions

D2, D10, D15.
