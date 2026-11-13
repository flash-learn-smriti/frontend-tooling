---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D20
---
# D20 · Launch failure

`ClaudeCli` returns `Left(Failure.process(executable, 127, message))` when `Process.start` throws (a missing worktree directory; a missing executable is not one: `setsid` starts and exits 127, a `crash` outcome as today); the chain run halts that unit with the `GateError` text (exit 1) where it used to report a crash. The one deliberate output change. *(planner)*
