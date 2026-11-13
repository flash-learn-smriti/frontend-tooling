---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D2
---
# D2 · upgrade grammar

`upgrade:` takes bare `name:constraint` entries; a `dev:` prefix is rejected. The applier reads the section from the pubspec and keeps it, sending `dev:` for a dev dependency. (user)
