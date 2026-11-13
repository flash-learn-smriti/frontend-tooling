---
id: 01-18
title: "restart on a merge-base change"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D6]
read: ["tool/agentctl/lib/src/orchestrator/run_chain.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
tests:
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "under the flag preflight exits 75 when the merge-base moved away from the root ref (A9)"
      - "under the flag a HEAD-only tool/agentctl change in preflight does not restart (A9)"
      - "(guard) without the flag a HEAD tool/agentctl change in preflight still exits 75 (A28)"
passes_at_red: ["(guard) without the flag a HEAD tool/agentctl change in preflight still exits 75 (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/run_chain_test.dart"]
forbid: []
commit: "feat(agentctl): restart on a new trusted merge-base"
---
# 01-18 · restart on a merge-base change

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

A [[specs/edit_agentctl/notes/self_hosting|self hosting]] run restarts only when its [[specs/edit_agentctl/notes/trusted_root|trusted root]] would change.

## Do

- `_agentctlCode()`: with a flagged root compare `git merge-base HEAD origin/dev` after preflight with `root.ref`; else as today.
- The log line names which ref moved.

## Don't

- Don't restart on a HEAD change under the flag.
