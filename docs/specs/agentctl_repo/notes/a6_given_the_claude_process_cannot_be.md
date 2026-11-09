---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A6
---
# A6 · Given the claude process cannot be

Given the claude process cannot be started (`Process.start` throws, e.g. its worktree directory is missing), when `ClaudeCli.run` launches, then it returns `Left(Failure.process(<executable>, 127, <error>))` instead of throwing, and the chain run halts at that unit with that message (D20).
