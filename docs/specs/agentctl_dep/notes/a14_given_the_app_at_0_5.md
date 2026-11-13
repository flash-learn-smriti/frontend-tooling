---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A14
---
# A14 · Given the app at 0.5.9+0

Given the app at `0.5.9+0`, then `0.5.10+1` is accepted and `0.5.10+0` and `0.5.10`
are rejected; a package version without a build number may not gain one.
