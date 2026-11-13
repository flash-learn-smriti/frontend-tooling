---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D3
---
# D3 · Increments

A package's `To` is exactly the next patch, minor (patch 0) or major (minor and patch 0) of its `From`; a version with a build number raises it by exactly one; one without may not gain one. (user)
