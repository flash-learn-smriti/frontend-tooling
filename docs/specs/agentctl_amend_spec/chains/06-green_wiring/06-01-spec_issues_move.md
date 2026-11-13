---
id: 06-01
title: "The spec-defect issue moves into SpecIssues"
packages: [tool/agentctl]
tdd: refactor
version: 0.89.0
decisions: [D11]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart
  - tool/agentctl/lib/src/chain/presentation/report/spec_issues.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/green_phase_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the spec-defect issue moves into SpecIssues"
---
# 06-01 · SpecIssues

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]] · [[specs/agentctl_amend_spec/notes/green_phase|GreenPhase]].

## Goal

The issues of a `spec_wrong` ruling live in one class, so the green phase stays small enough to
take the amendment. No behaviour changes.

## Do

- `lib/src/chain/presentation/report/spec_issues.dart`, a new file: `SpecIssues` as its note
  describes, holding `GreenPhase.openSpecDefect` moved word for word as
  `Future<void> openSpecDefect(Step s, Map<String, Object?> dispute, Map<String, Object?> verdict)`.
- `green_phase.dart`: delete `openSpecDefect`, take `required this.issues` (`SpecIssues`), and
  call `issues.openSpecDefect(s, dispute, verdict)` in the `spec_wrong` case. Drop each of
  `repo`, `github` and `reporter` from its constructor once nothing in the file uses it.
- Regenerate and commit the DI config (`dart run tool/agentctl/bin/gen.dart tool/agentctl` from
  the repo root).
- Add `MockSpecIssues extends Mock implements SpecIssues` to `test/support/mocks.dart`. In
  `test/chain/presentation/phases/green_phase_test.dart`, `build()` passes one stubbed to complete; every case keeps its name and
  its assertions.

## Don't

- Don't change the issue's title, body, labels or sub-issue link: steps 06-02 and 06-03 do,
  with tests.
- Don't touch the ruling switch beyond the call.
