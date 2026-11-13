---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# ChainRun

The chain orchestrator: runs a chain's steps, gates, review and wrap-up.

Where it lives: `tool/agentctl/lib/src/orchestrator/run_chain.dart`, `class ChainRun` (about 3.9k lines).

## Facts

- Built by `_runChain` in `entry.dart`, and in tests by the `chainRun` helper and the direct constructions in `test/run_chain_test.dart` plus one in `test/agentctl_codegen_test.dart`.
- Gets `git` (03-01), `launcher` (07-03), `clock` (07-04), `repo`, `ledger`, `infra` (07-05) injected (not `retry`: that name is its `--retry` flag); its GitHub calls are folded in 04-04; it folds `AgentRunner` in 06-05.
- Splitting it is `agentctl_chain_run_split`; this feature only changes its wiring and call sites.
- `test/run_chain_test.dart` takes about 13 minutes and is never in a `verify:` (D18).

## Decisions

D9, D11, D12, D18.
