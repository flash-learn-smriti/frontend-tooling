---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D19
---
# D19 · Repo

`Repo` stays a throwing policy class (`commit`, scope, drift, secrets, `protectedChanges`) with `gitRepository` injected; `Halt` is untouched; the `Git` class is deleted in 03-10. *(planner)*
