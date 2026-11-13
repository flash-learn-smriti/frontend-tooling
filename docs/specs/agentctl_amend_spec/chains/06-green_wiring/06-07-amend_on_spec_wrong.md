---
id: 06-07
title: "A spec_wrong ruling in green amends the spec, then red-fixes"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D21]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart
stubs: |
  // lib/src/chain/presentation/phases/green_phase.dart — not a tdd-stub:
  // GreenPhase takes `required this.specDisputes` (SpecDisputes) in place of
  // `issues`; `run` keeps its signature, and at red its `case 'spec_wrong':`
  // body is `throw UnimplementedError('tdd-stub');`.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/green_phase_test.dart
    cases:
      - "a spec_wrong ruling hands the dispute to SpecDisputes for the green phase (A1)"
      - "after an amendment the red-fix runs on the amended step with the entry's ruling text (A4)"
      - "after the amendment's red-fix green climbs again from the disputed rung with the ruling text and the corrected note (A4)"
      - "a halt from SpecDisputes stops green before any red-fix (A13)"
      - "test_wrong and implementer_wrong rulings never reach SpecDisputes (A14)"
passes_at_red:
  - "test_wrong and implementer_wrong rulings never reach SpecDisputes (A14)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/green_phase_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a spec_wrong ruling in green amends the spec"
---
# 06-07 · Amend on spec_wrong

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/green_phase|GreenPhase]] · [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] ·
[[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] · [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]].

## Goal

The chain no longer halts on the first `spec_wrong` ruling of a step in green: the spec is
amended and the step continues as after `test_wrong`. Every refusal still halts as today
(A1, A4, A13, A14).

## Do

- `green_phase.dart`: replace `required this.issues` by `required this.specDisputes`,
  regenerate the DI config (`bin/gen.dart`), and say in the class comment that a spec dispute is
  amended. In `case 'spec_wrong':`:
  - `final entry = await specDisputes.amend(s, dispute, verdict, phase: 'green')`;
  - `s = chain.steps.firstWhere((x) => x.id == s.id)`;
  - `final t = rulingText(entry)`, `await redFix(s, t)`, `ruling = '$t\n\n$correctedNote'`.
- `test_wrong` and the default branch stay as they are, `test_wrong` building its text with
  `rulingText` (the same text).
- At red, the test-writer adds `MockSpecDisputes` to `test/support/mocks.dart`. Tests extend
  `build()` with it, its `amend` answering the entry with
  `'amendment': {'sha': 'abc12345deadbeef', 'summary': 's'}`. The amended-step case replaces
  01-01 in `u.store`'s `chain` inside that answer, by a step whose title is `Amended`, and reads
  the title from the red-fix ladder's brief. The halt case has `amend` throw a `Halt` `h`, expects
  `throwsA(same(h))`, and verifies no `green/red-fix` climb.

## Don't

- Don't open an issue or halt in this phase for a spec dispute: `SpecDisputes` does (D21).
- Don't seed the ruling on resume yet: step 06-08 does.
