---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A10
---
# A10 · Given feature-start <topic> --self-hosting

Given `feature-start <topic> --self-hosting`, when the worktree is ready, then
`tool/agentctl` was tested with coverage there, the new requirements.md carries
`coverage_floor: <percent>` beside `self_hosting: true`, and it is committed and pushed as
`docs(<topic>): agentctl coverage floor`; a failing suite stops feature-start with the failure
and writes no floor; without `--self-hosting` there is no coverage run and no key.
