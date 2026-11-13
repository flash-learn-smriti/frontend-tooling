---
id: 07-02
title: "The arbiter rules a gate dispute from the gate's own result"
packages: [tool/agentctl]
tdd: strict
decisions: [D20]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/arbiter.dart
stubs: |
  // lib/src/chain/presentation/agents/arbiter.dart, in Arbiter
  /// Rules [dispute] of [phase]'s gate ([gate], its argv) from the spec and
  /// that gate's result, run now.
  Future<Map<String, Object?>> arbitrateGate(
    Step s,
    Map<String, Object?> dispute, {
    required String phase,
    required List<String> gate,
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/agents/arbiter_test.dart
    cases:
      - "arbitrateGate runs the gate once and launches the arbiter, both under key 01-01/check/arbiter (A29)"
      - "the gate arbiter's brief holds the dispute and the gate's result as JSON, without the gate name (A29)"
      - "the gate arbiter's brief names the phase and holds the step's context (A29)"
      - "arbitrateGate returns the arbiter's verdict (A29)"
exemplar: tool/agentctl/test/chain/presentation/agents/agent_launcher_recovery_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/arbiter_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the arbiter rules a gate dispute"
---
# 07-02 · Gate arbiter

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]].

## Goal

A dispute of the red or the check gate gets a ruling from the spec, on what the gate reports
now rather than on the agent's word (A29).

## Do

- `arbiter.dart`: `arbitrateGate` of the stubs, beside `arbitrate` and shaped like it. It runs
  `gateRunner.runGate(gate, key: '${s.id}/$phase/arbiter')`, then
  `agents.runFixed(key: '${s.id}/$phase/arbiter', role: role('arbiter'), …)` and returns its
  `structured`.
- The brief is `sections([...])`:
  - `You are the **arbiter** for a dispute of the <phase> gate in step <id> of **<topic>**,
    chain <tag>. The agent says the gate can't honestly pass.`;
  - `The dispute`, fenced JSON;
  - `What the gate reports now`, the run's `json` without `gate`, fenced JSON;
  - `Ground rules` (`writes: false`) and `ctx.text` of `stepContext(…, role('arbiter'), …)`.
- Tests add a group to `arbiter_test.dart`, stubbing `runGate` and `runFixed` as its existing
  `arbitrate` cases do, with `phase: 'check'` and the gate `['check', 'topic', '01-01']`.

## Don't

- Don't change `arbitrate`: test disputes keep their own brief and key.
- Don't run tests here: the gate's own result is the evidence.
