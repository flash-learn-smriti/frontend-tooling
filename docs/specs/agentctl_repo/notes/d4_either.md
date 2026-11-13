---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D4
---
# D4 · Either

The domain interfaces return `Either<Failure, T>`: git, GitHub, board, `AgentRunner`, `ProcessControl.userId`; every legacy caller folds with `orThrow()`. (user)
