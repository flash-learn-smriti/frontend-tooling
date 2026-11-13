---
id: 01-05
title: characterize steps in the chain run
goal: G2
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D25]
read: [tool/agentctl/lib/src/orchestrator/run_chain.dart, tool/agentctl/lib/src/orchestrator/briefs.dart, tool/agentctl/prompts/test-writer.md, tool/agentctl/test/run_chain_test.dart]
tests:
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "a characterize step goes from red to polish without launching an implementer (A47)"
      - "a failing characterize case halts the chain with its output and no implementer (A48)"
      - "a failing characterize case halts even when the test-writer reports done (A48)"
      - "a resumed characterize step after red does not launch the implementer (A47)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): run characterize steps without a green phase"
---
# 01-05 · Characterize in the run

Part of [[specs/orchestrator_v3/plan|plan]] · goal G2 · mode defined in [[specs/orchestrator_v3/notes/characterize|characterize]].

## Goal

A characterize step runs red → polish → check, and a property that finds a real bug stops the run for you instead of being quietly weakened.

## Do

- [[specs/orchestrator_v3/notes/chain_run|ChainRun]] phase loop and `nextUnit()`: a characterize step goes red → snap (if goldens) → polish → check; never green, also on resume.
- `phaseRed` for characterize: the test-writer's brief gets a characterize section — "write the listed cases; apply the step's `pubspec.yaml` bullets (dev_dependencies, version); change no `lib/` file; a failing case is a **finding**: don't change its generator, assertion or name to make it pass — finish `done` and list it in notes". No `selfCheck` for characterize (the test-writer must not iterate against red).
- After the test-writer returns (any status), run the red gate once; non-empty `characterize_failing` → `throw Halt('red', ...)` with the gate details — no retry, no ladder. Missing cases or lib changes go through the normal red retries.
- Any step mode: the red brief allows the step's `pubspec.yaml` bullets (a new dev dependency the tests need, the version bump) — say so in the brief builder, not only in the prompt.
- Tests use `FakeGates` with a characterize step and a scripted red whose data carries `characterize_failing`, and `FakeRunner` recording roles.

## Don't

- Don't route a failing characterize case to the test-writer or the implementer.
