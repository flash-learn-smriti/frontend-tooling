---
id: 01-11
title: "agent changes and commit scope include agentctl"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D8]
read: ["tool/agentctl/lib/src/step_context.dart", "tool/agentctl/lib/src/orchestrator/run_chain.dart"]
files:
  - tool/agentctl/lib/src/step_context.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
tests:
  - file: tool/agentctl/test/orchestrator_units_test.dart
    cases:
      - "agentChanges under the flag includes a modified tool/agentctl file (A13)"
      - "agentChanges under the flag includes an untracked tool/agentctl file (A13)"
      - "(guard) agentChanges without the flag drops tool/agentctl files (A28)"
      - "inAnyPackage with selfHosting accepts tool/agentctl paths and not tool/setup (A13)"
passes_at_red: ["(guard) agentChanges without the flag drops tool/agentctl files (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart"]
forbid: []
commit: "feat(agentctl): step scope sees agentctl under self hosting"
---
# 01-11 · agent changes and commit scope include agentctl

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

Under [[specs/edit_agentctl/notes/self_hosting|self hosting]] the gates and commits see what an agent changed in `tool/agentctl`.

## Do

- `StepContext.agentChanges`: filter with `isProtectedPath(path, selfHosting: plan.selfHosting)`; untracked files also under `tool/agentctl/` with the flag.
- `run_chain.dart`: `inAnyPackage` becomes top-level `bool inAnyPackage(String path, {bool selfHosting = false})`; its four `const CommitScope(allowed: inAnyPackage)` callers become non-const closures passing the run's flag.

## Don't

- Don't widen `alwaysAllowed` in `orchestrator_gates.dart`.
