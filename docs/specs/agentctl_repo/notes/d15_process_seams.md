---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D15
---
# D15 · Process seams

`Shell` keeps `ProcResult` (a non-zero exit is data) (user); `SandboxLauncher` likewise; `ProcessControl` sits below `Shell` and uses `dart:io` directly. *(planner)*
