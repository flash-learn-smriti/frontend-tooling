---
id: 06-04
title: "The fixer brief names agentctl coverage"
packages: [tool/agentctl]
tdd: strict
decisions: [D25]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/chain_gate.dart
tests:
  - file: tool/agentctl/test/chain/presentation/gates/chain_gate_test.dart
    cases:
      - "the chain-gate fixer's brief says a red agentctl_coverage means tool/agentctl's line coverage fell below its floor and asks for unit tests of the code the chain added or left untested (A8)"
      - "the chain-gate fixer's brief says never to lower coverage_floor (A8)"
      - "(guard) the chain-gate fixer's brief still asks for tests of the uncovered lines when diff coverage is below 90 % (A8)"
passes_at_red:
  - "(guard) the chain-gate fixer's brief still asks for tests of the uncovered lines when diff coverage is below 90 % (A8)"
exemplar: tool/agentctl/test/workspace/data/repositories/config_repository_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/gates/chain_gate_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the chain-gate fixer knows what a red agentctl_coverage asks"
---
# 06-04 · The coverage brief

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]].

## Goal

A fixer facing a red `agentctl_coverage` knows to add unit tests and not to touch the floor (A8).

## Do

- `chain_gate.dart` `greenOrFix`: in the fixer's **Your task** text, after "Coverage below 90 %:
  add tests for the uncovered lines listed.", add: "`agentctl_coverage` red: tool/agentctl's line
  coverage fell below its floor (`coverage_floor` in the spec's requirements.md); add unit tests
  for the code this chain added or left untested. Never lower `coverage_floor`."
- Tests in 06-03's file, with its construction: a chain gate red outside tests (so the single
  fixer climbs); capture climb's `brief:` and call it with `(1, [<the failing outcome>], null)`;
  assert `contains` on the phrases the case names (`fell below its floor`, `add unit tests`,
  `Never lower \`coverage_floor\``, and for the guard `Coverage below 90 %`).

## Don't

- Don't change `_fixPackages`' brief or anything else in `chain_gate.dart`.
- Don't edit 06-03's cases.
