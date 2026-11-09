---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A17
---
# A17 · Given a human step naming design

Given a human step naming `design` and `core`, then `version: {design: 7.16.0, core: 2.9.0}`
and `deps: {design: {add: [...]}}` are read per package, and a scalar `version:` or a top-level
`add:` on it is rejected.
