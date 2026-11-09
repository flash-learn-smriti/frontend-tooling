---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D6
---
# D6 · semantic equality

"Equals the current constraint" is semantic: both sides through `pub_semver`'s `VersionConstraint.parse`, so `^1.2.0` equals `>=1.2.0 <2.0.0`. `tool/agentctl` gains `pub_semver:^2.2.0` through step 01-04's `deps:`. Text that does not parse is compared trimmed. (user)
