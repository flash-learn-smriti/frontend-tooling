---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D8
---
# D8 · the host environment

Every `Platform.environment` read in `lib/` goes through [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]]: interface in `workspace/domain`, `IoHostEnvironment` and `MapHostEnvironment` in `workspace/data`, a root-scope lazy singleton. (user)
