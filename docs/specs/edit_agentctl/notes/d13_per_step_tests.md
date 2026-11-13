---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D13
---
# D13 · Per-step tests

For a `dart test` package, polish `--verify`, check's fallback and the quick gate run the named plus touched test files (A19, A20); Flutter packages unchanged. `dart test` has no `--no-pub`: a resolution failure inside the sandbox is an infra failure.
