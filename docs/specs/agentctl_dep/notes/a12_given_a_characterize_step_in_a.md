---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A12
---
# A12 · Given a characterize step in a

Given a `characterize` step in a Flutter package with no `fuzz_support` (at the
baseline or added earlier), when it doesn't add `dev:fuzz_support`, then `plan-check` rejects it;
it is accepted when it adds it, when an earlier step did, and in a pure Dart package.
