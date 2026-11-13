---
id: 01-27
title: "refactor phases, hook env and green gate"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D18]
read: ["tool/agentctl/lib/src/orchestrator/run_chain.dart", "tool/agentctl/lib/src/commands/green.dart", "tool/agentctl/lib/src/orchestrator/briefs.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/commands/green.dart
  - tool/agentctl/lib/src/orchestrator/briefs.dart
tests:
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "a refactor step skips red and runs green, polish and check (A24)"
      - "every agent launch of a refactor step carries AGENT_TDD=refactor (A24)"
      - "the refactor green brief allows moving and splitting tests and forbids changing assertions (A24)"
      - "the green gate of a refactor step accepts test edits (A24)"
      - "(guard) a strict step still runs red first (A28)"
passes_at_red: ["(guard) a strict step still runs red first (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/run_chain_test.dart"]
forbid: []
commit: "feat(agentctl): run tdd refactor steps"
---
# 01-27 · refactor phases, hook env and green gate

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

## Goal

The chain runs a [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]] step end to end.

## Do

- `nextUnit` / `runStep`: skip red for `refactor` like `none`.
- Every agent launch env gets `AGENT_TDD=<step.tdd>`.
- `phaseGreen` brief for `refactor`: move and split as the step says; every case keeps its exact name; never change an assertion; `verify:` must pass.
- `green.dart`: no red commit needed and no test-edit check for `refactor`.
- `briefs.dart`: `refactor` gets no harness section.

## Don't

- Don't let the test-writer run for a refactor step.
