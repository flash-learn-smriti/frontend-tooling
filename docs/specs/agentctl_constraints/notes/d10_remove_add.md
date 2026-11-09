---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D10
---
# D10 · remove plus add stays legal

`remove: [foo]` with `add: ["dev:foo:^2.0.0"]` stays legal: it is the only way to move a package between `dependencies` and `dev_dependencies`. Only `upgrade:` together with `add:` or `remove:` of one name is rejected. (user)
