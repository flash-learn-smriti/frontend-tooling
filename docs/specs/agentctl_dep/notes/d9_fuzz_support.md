---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D9
---
# D9 · fuzz_support

A `characterize` step must add `dev:fuzz_support` only in a Flutter package without it; `tool/agentctl` and `fuzz_support` itself are exempt. (user: no objection)
