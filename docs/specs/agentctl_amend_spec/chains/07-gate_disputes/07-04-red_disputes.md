---
id: 07-04
title: "A red-gate dispute is arbitrated, and an amendment re-runs the red gate"
packages: [tool/agentctl]
tdd: strict
decisions: [D19]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/red_phase.dart
stubs: |
  // lib/src/chain/presentation/phases/red_phase.dart — not a tdd-stub:
  // RedPhase takes `required this.disputes` (GateDisputes); `run` keeps its
  // signature.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/red_phase_test.dart
    cases:
      - "red climbs arbitrated, and a test_dispute is settled through GateDisputes for the red gate (A29)"
      - "after an amendment red climbs again from the gate on the amended step (A30)"
      - "after any other ruling red climbs again from the disputed rung with the ruling in its brief (A31)"
      - "a red that passes without a dispute commits as today (A29)"
passes_at_red:
  - "a red that passes without a dispute commits as today (A29)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/red_phase_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): arbitrate a dispute of the red gate"
---
# 07-04 · Red disputes

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]].

## Goal

A test-writer whose cases already pass because an earlier step built the behaviour no longer
escalates to Opus and halts: the arbiter rules, and an amended `passes_at_red:` lets the red gate
pass (A29, A30, A31).

## Do

- `red_phase.dart`: take `required this.disputes`, regenerate the DI config (`bin/gen.dart`).
  Wrap the climb in a loop, as green's: `ruling`, `startRung` and `first` (from `gateFirst`)
  start as today, and the climb passes `arbitrated: true`, `gateFirst: first` and `startRung`.
- The brief gains `('Arbiter ruling on your gate dispute', ruling ?? '')` after `Ground rules`.
- When `r.passed`, commit as today and return. Otherwise
  `ruling = await disputes.settle(s, r, phase: 'red', gate: gate)`, `first = ruling == null`,
  `startRung = r.rung < 1 ? null : r.rung`, and `s = chain.steps.firstWhere((x) => x.id == s.id,
  orElse: () => s)`, so an amended step reaches the next climb.
- Build `ctx = stepContext(…)` and the `characterize` flag inside the loop, so the next brief
  holds the amended step; keep `gate` a local outside it.
- At red, the test-writer adds `MockGateDisputes` to `test/support/mocks.dart`, and
  `arbitrated: any(named: 'arbitrated')` and `startRung: any(named: 'startRung')` to every
  `ladder.climb` stub and verify in the test file: mocktail matches an omitted named argument
  against its default, so the existing stubs would answer null once red passes `arbitrated: true`.
- Tests extend the file's `build()` with that mock. The amendment case replaces 01-01 in
  `u.store`'s `chain` inside the `settle` answer (`null`), and reads `gateFirst: true` and the
  amended title from the second climb.

## Don't

- Don't change `_characterizeHalt`: a failing characterize case is still a finding.
- Don't run a red-fix: the amended step is judged by the red gate itself (D19).
