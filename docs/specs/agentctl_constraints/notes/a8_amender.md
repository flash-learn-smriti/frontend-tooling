---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A8
---
# A8 · the amender keeps the disputed step's upgrade:

Given a disputed step with `deps: {upgrade: ["path:^1.9.0"]}`, when an amendment changes it to `["path:^1.9.1"]`, adds `"meta:^1.16.0"` to it or drops it, then `amendedDepsIssues` returns `<path>: amends deps: beyond new add: entries`. Given an amendment that only adds `add: ["collection:^1.19.0"]` and keeps `upgrade:`, then there is no issue. Given a multi-package disputed step where the amendment gives a package that had no `deps:` an `upgrade:` entry, then it is the same issue. Given a later (not disputed) step, any `upgrade:` change has no issue.

`prompts/plan-amender.md` says that in the disputed step `remove:` and `upgrade:` stay as they are.

## Decisions

D8.
