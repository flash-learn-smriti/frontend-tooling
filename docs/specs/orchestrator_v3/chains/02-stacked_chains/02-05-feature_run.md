---
id: 02-05
title: feature-run and restack commands
goal: G4
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D2, D11]
read: [tool/agentctl/lib/agentctl.dart, tool/agentctl/lib/src/orchestrator/entry.dart, justfile]
stubs: |
  // tool/agentctl/lib/src/orchestrator/stack.dart
  /// Runs every chain of [topic] whose PR is neither ready nor merged, in order, via [runChain];
  /// returns the first non-zero exit code (75 included), or 0.
  Future<int> featureRun(Workspace ws, String topic, {required GitHub gh, required Future<int> Function(int chain) runChain, void Function(String line)? say});
tests:
  - file: tool/agentctl/test/feature_run_test.dart
    cases:
      - "runs every chain that is not ready or merged, in order (A15)"
      - "stops at the first failing chain and never starts the next (A15)"
      - "re-running starts again at the first unfinished chain (A15)"
      - "returns 0 and runs nothing when every chain is ready or merged (A16)"
      - "stops at an unfinished human chain, naming it"
      - "passes a restart code through unchanged"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): feature-run and restack commands"
---
# 02-05 · `feature-run` and `restack`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G4 · rules in [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

One command runs a whole feature unattended, chain after chain; another brings the stack up to date after you merge.

## Do

- `featureRun`: `Plan.load`; for each chain in order: its PR (`findPr(head:)`) ready or merged → skip; a human chain (01-01's `Chain.isHuman`) → say `'chain NN is run by hand — finish it, then re-run'` and return 1; else `rc = await runChain(n)`; `rc != 0` → return `rc`.
- `lib/agentctl.dart`: `case 'feature-run'` → `featureRun(..., runChain: (n) => runChainCommand(ws, topic, n))` returning its int directly (like `run-chain`); `case 'restack'` → `restack(...)`, printing the action lines; both in the `usage` text under "Feature lifecycle".
- `justfile` `feature-run *ARGS` (TOPIC=): run `agentctl feature-run`; while the exit code is 75, run it again, at most 10 times.
- `justfile` `restack *ARGS` (TOPIC=).
- Tests use `FakeGitHub` PR states and a fake `runChain` that records chain numbers and returns scripted codes.

## Don't

- Don't run chains in parallel.
- Don't let `feature-run` skip a halted chain — a halt's non-zero exit ends the run.
