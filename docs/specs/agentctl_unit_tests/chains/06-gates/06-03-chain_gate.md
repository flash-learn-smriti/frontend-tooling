---
id: 06-03
title: "ChainGate"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/gates/chain_gate_test.dart
    cases:
      - "a green chain gate runs once with key chain-gate and commits 'chore(topic): chain 01 green' with phase chain-gate and no rung; an existing chain-gate commit skips it all (A14)"
      - "a chain gate red only in tests climbs one fixer per failing package with that package and the quick gate since HEAD, then re-runs the gate and commits that rung (A14)"
      - "a chain gate red outside tests climbs one fixer with key chain-gate and the failure as prior (A14)"
      - "runBench runs the bench gate and writes its JSON to the chain's bench file; an existing file or a broken outcome writes nothing (A14)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/gates/chain_gate_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the chain gate"
---
# 06-03 · ChainGate

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The chain gate's commit, its scoped fixers and the bench run are pinned on ChainGate (A14).

## Do

- `chain_gate_test.dart`: ChainGate (`lib/src/chain/presentation/gates/chain_gate.dart`,
  constructor :30) from a `RunUnit`'s `ctx`, `store`, `ws`, `paths`; `git` a
  MockGitRepositoryInterface (`head` → `Right('abc')`), `ladder` a MockLadder, `gateRunner`
  a MockGateRunner, `committer` a MockCommitter (`chainBase` → `'base'`, `commitPhase`),
  `support` a MockRunSupport, `lessons` a MockLessons (`forRole` → `''`).
- Red only in tests: a failing outcome whose data has `checks: {test: false, lint: true, …}` and
  `failing_packages: {'packages/demo': ['a fails']}`; the fixer climb's key is
  `chain-gate/demo`, `packages:` `packages/demo`, gate `quick topic --since=abc`.
- Gate argument lists: `['chain-gate', 'topic', '01', '--base=base']` (the first run may add
  `--no-cache`; that is GateRunner's, 06-01).
- Bench: `runBench` writes `u.paths.bench('01')`; read it back with `u.files`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't pin the fixer's task text here; 06-04 changes it.

## Replaces

From `test/e2e/gates/chain_gate_test.dart` unless named:

- "a run has no goal gate: the chain gate is the only workspace gate" → case 1
- "a chain gate red only in tests gets one scoped fixer per failing package" → case 2
- `test/e2e/gates/gate_runner_test.dart` "a gate that fails on pub.dev a test failure without pub.dev in it still gets the fixer" → case 3 (and 06-01)
- `test/e2e/phases/snap_phase_test.dart` "a step that declares goldens gets a snap commit between green and polish" → case 4 (the bench run it made; and 05-05)
