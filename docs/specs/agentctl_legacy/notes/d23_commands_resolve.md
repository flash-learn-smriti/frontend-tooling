---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D23
---
# D23 · commands resolve adapters

A command resolves the adapter a call below it now requires from the root scope (`GetIt.instance<FileStore>()`, `<Clock>()`, `<LockStore>()`, `<ProcessControl>()`, `<HostEnvironment>()`, `<GitRepositoryInterface>()`); no `core/cli` getter is added. *(planner)*
