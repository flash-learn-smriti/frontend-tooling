---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D21
---
# D21 · The native-asset seed requires the locked sqlite3mc download

`seedNativeAssets` took any `download-*` directory as a seeded cache, and the main checkout held only old `libsqlite3.so` downloads, so an offline build of the locked sqlite3 3.9.1 reached for github.com ([[specs/agentctl_integration_test/notes/probe_findings|P4]]). A cache now counts only when it holds the exact [[specs/agentctl_integration_test/notes/sqlite3mc_download|sqlite3mc download]] of the locked version, in the worktree (skip) or in a main checkout (copy from it); otherwise the existing `GateError` stops the run. When that download can't be determined, the old any-`download-*` check applies. This covers feature-start and every deps phase as well as preflight. (user: exact hash over the library file name; the fallback is *(planner)*)

## Decisions

[[specs/agentctl_integration_test/notes/d8_warm_state|D8]]
