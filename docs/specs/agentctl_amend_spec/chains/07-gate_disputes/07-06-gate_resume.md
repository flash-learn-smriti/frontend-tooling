---
id: 07-06
title: "A step whose last commit is an amend re-runs its next gate first"
packages: [tool/agentctl]
tdd: strict
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/step_pipeline.dart
stubs: |
  // lib/src/chain/presentation/phases/step_pipeline.dart — not a tdd-stub:
  // `run` keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/step_pipeline_test.dart
    cases:
      - "an amend as the step's last commit before its red commit gives red gateFirst (A32)"
      - "an amend as the step's last commit after green gives check gateFirst (A32)"
exemplar: tool/agentctl/test/chain/presentation/phases/step_pipeline_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/step_pipeline_test.dart test/chain/presentation/phases/green_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an interrupted gate amendment re-runs its gate first"
---
# 07-06 · Gate resume

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]].

## Goal

A run stopped right after a gate dispute's amend commit resumes by judging the amended step with
the gate it disputed, not with an agent (A32).

## Do

- `step_pipeline.dart`: the first phase run gets `gateFirst` when the step's last commit is
  `human` or `amend`, and every later phase gets false, as today.
- The phase that runs is the one whose gate the amendment answered: red when the step has no red
  commit yet, check when green is done. Green after a green amend runs its pending red-fix
  (step 06-08) and then climbs gate first; that extra gate run is harmless.
- Tests follow the file's human case: `u.commit('aaaaaaaa1', '01-01', 'amend')` alone for red,
  and `red`, `green`, `amend` for check, recording `gateFirst` per phase.

## Don't

- Don't change `chain_run.dart` or any phase.
