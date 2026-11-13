---
id: 07-05
title: "A check-gate dispute is arbitrated, and an amendment re-runs the check gate"
packages: [tool/agentctl]
tdd: strict
decisions: [D19]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/check_phase.dart
stubs: |
  // lib/src/chain/presentation/phases/check_phase.dart — not a tdd-stub:
  // CheckPhase takes `required this.disputes` (GateDisputes); `run` keeps
  // its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
    cases:
      - "the fixer climbs arbitrated, and a test_dispute is settled through GateDisputes for the check gate (A29)"
      - "after an amendment the check gate runs first and a pass commits the step done (A30)"
      - "after any other ruling the fixer climbs again from the disputed rung with the ruling in its brief (A31)"
      - "the fixer brief names outside_files and when to dispute it (A31)"
      - "outside_packages still halts before any fixer (A29)"
passes_at_red:
  - "outside_packages still halts before any fixer (A29)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/check_phase_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): arbitrate a dispute of the check gate"
---
# 07-05 · Check disputes

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]].

## Goal

When `files:` misses a file the **Do** list forces to change, the first fixer that says so gets a
ruling, and an amended `files:` lets the check gate pass, without four more rungs and a manual
fix (A29, A30, A31).

## Do

- `check_phase.dart`: take `required this.disputes`, regenerate the DI config (`bin/gen.dart`).
  Wrap the fixer climb in a loop, as green's: the climb passes `arbitrated: true`,
  `gateFirst: first` and `startRung`, and its brief gains
  `('Arbiter ruling on your gate dispute', ruling ?? '')` after `Ground rules`.
- On a dispute: `ruling = await disputes.settle(s, r, phase: 'check', gate: gate)`,
  `first = ruling == null`, `startRung = r.rung < 1 ? null : r.rung`, and
  `s = chain.steps.firstWhere((x) => x.id == s.id, orElse: () => s)`. On a pass, the `check-fix`
  and done commits follow as today.
- The fixer's task list gains: "- `outside_files`: a hand-written file the step's `files:` does
  not list changed. Undo that change, unless the step's **Do** forces it: then return
  `test_dispute` naming the file and the **Do** bullet."
- Build the fixer's `ctx = stepContext(…)` inside the loop, so the next brief holds the amended
  step. The climb's `haltIf` halts, as the first gate run does, on any `_humanOnlyCheck` finding,
  so a gate-first re-run after an amendment keeps those halts.
- At red, the test-writer adds `arbitrated: any(named: 'arbitrated')`,
  `startRung: any(named: 'startRung')`, `gateFirst: any(named: 'gateFirst')` and
  `haltIf: any(named: 'haltIf')` to every `ladder.climb` stub and verify in the test file
  (`build()`, `noClimbNoCommit()`): mocktail matches an omitted named argument against its default.
- Tests extend the file's `build()` with the `GateDisputes` mock of step 07-04; the amendment case has the second
  climb pass at rung 0 and verifies the done commit.

## Don't

- Don't move `outside_files` into `_humanOnlyCheck`, and don't take anything out of it.
- Don't change the first gate run or its halts.
