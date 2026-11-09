---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A7
---
# A7 · Given the flag

Given the flag, when `just chain` or `just feature-run` starts, then the launcher prepares the trusted root at the merge-base, compiles it and execs that binary, never `dart run` of the worktree; a run under the flag with no `AGENT_TRUSTED_ROOT`, or a trusted binary started where the committed flag is off, fails before any git or GitHub call; a root at an older merge-base exits 75 so the launcher moves it; without the flag the recipes run as today.
