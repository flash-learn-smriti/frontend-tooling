---
id: 01-01
title: runner human key in plan-check and run-chain
goal: G1
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D1, D2, D32]
read: [tool/agentctl/lib/src/spec.dart, tool/agentctl/lib/src/commands/plan_check.dart, tool/agentctl/lib/src/orchestrator/run_chain.dart, tool/agentctl/test/_fixture.dart, tool/agentctl/test/workflow_git_test.dart]
stubs: |
  // tool/agentctl/lib/src/spec.dart
  const runnerModes = {'agent', 'human'};
  class Step { String get runner; bool get isHuman; }   // runner defaults to 'agent'
  class Chain { bool get isHuman; }                     // every step is human
  // tool/agentctl/lib/src/commands/plan_check.dart
  List<String> runnerIssues(Plan plan);
tests:
  - file: tool/agentctl/test/workflow_git_test.dart
    cases:
      - "plan-check accepts a chain whose steps are all runner human (A8)"
      - "plan-check rejects a chain that mixes runner human and agent steps (A8)"
      - "plan-check rejects a runner value other than agent or human"
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "run-chain refuses a human chain before any branch, PR or commit (A7)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): runner human steps"
---
# 01-01 · `runner: human`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G1 · chain 01 (a [[specs/orchestrator_v3/notes/human_chain|human chain]]).

## Goal

A step can say it's run by hand. A chain of such steps is rejected by `run-chain` before it touches git or GitHub, and plan-check refuses a chain that mixes human and agent steps.

## Do

- Bump `tool/agentctl/pubspec.yaml` `version:` 0.4.3 → 0.5.0 (first step of chain 01).
- `spec.dart`: add `runnerModes`, `Step.runner` (`_string('runner')`, empty → `'agent'`), `Step.isHuman`, and `Chain.isHuman` (non-empty and every step human).
- `plan_check.dart` `stepIssues`: an explicit `runner` outside `runnerModes` → `'runner must be one of agent|human'`.
- `plan_check.dart`: `runnerIssues(plan)` → one issue per chain whose steps disagree: `'<chain dir>: mixes runner human and agent steps'`; call it from `planIssues` next to `goalIssues`.
- [[specs/orchestrator_v3/notes/chain_run|ChainRun]] `preflight()`: right after `chain = plan.chain(n)` and before the branch check, fetch or any GitHub call, `throw GateError('chain ${chain.tag} is run by hand — follow its step files')` when `chain.isHuman`.
- Tests build steps with `stepFile(id: ..., extra: 'runner: human\n')` (the `extra` text is spliced before the closing `---`, so it needs the trailing newline). The run-chain case asserts the [[specs/orchestrator_v3/notes/gate_error|GateError]] message, `FakeGitHub.events` empty, no new branch in `git branch --list`, and an unchanged `HEAD`.

## Don't

- Don't add an unknown-key check for step frontmatter — other keys are legitimately free-form.
- Don't make `runner` required; every existing plan omits it.
