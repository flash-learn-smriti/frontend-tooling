---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D5
---
# D5 · naming the conflict

The conflicting package is named deterministically: every other pubspec of the workspace that lists a package of the failed call, with its constraint, then pub's own text from its first `Because` line. Pub's prose is never parsed. (user)
