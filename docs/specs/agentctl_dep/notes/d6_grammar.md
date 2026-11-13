---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D6
---
# D6 · Grammar

`add:` entries are pub-add descriptors `[dev:]name[:constraint]`; a pub.dev name needs a real constraint (not `any`); a workspace package is the bare name; `{` sources, `override:`, invalid names and Flutter SDK packages are rejected; `remove:` takes bare names; `deps:` has no other keys. A name missing from pub.dev halts the deps phase. (user: no objection)
