---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D22
---
# D22 · the check gate judges the net change

`StepContext.agentChanges` is the step's change against its base (`changesSince(base)`), kept to the paths an agent touched: a commit of the step that is neither `human` nor `deps`, or the uncommitted tree. So a file an agent changed and a later commit restored clears `outside_files`, which a union of per-commit changes never did (6 halts in October). The pubspec guard reads the same list. This lands before the `files:` amendment, which could otherwise be followed by an unclearable `D` or `M` on a reverted path. (user)
