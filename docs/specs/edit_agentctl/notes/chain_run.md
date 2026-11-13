---
tags:
  - spec-note
topic: edit_agentctl
kind: entity
---
# ChainRun

The class that runs one chain: preflight, every step's phases, the chain gate, reviews and wrap-up.
`_runChain` (`entry.dart`) builds it after the startup checks; the plan itself is loaded in its
`preflight`.

Where it lives: `ChainRun` in `tool/agentctl/lib/src/orchestrator/run_chain.dart` (about 3.8k lines);
tests through `chainFixture` in `tool/agentctl/test/run_chain_test.dart`.

## Facts

- This feature gives it the run's `selfHosting` flag (01-05) and its `TrustedRoot` (01-15, 01-16),
  both from `_runChain`; nothing in it re-reads the flag from the working tree.
- Prompts are read per agent launch (`basePromptFile`, `role.promptFile`); `planIssues` in preflight
  loads `Budgets` on its own today.
- `_requireProtected` runs after every agent launch and gate; `_humanOnlyCheck` lists the check keys
  that halt.

## Decisions

D3, D8, D29.
