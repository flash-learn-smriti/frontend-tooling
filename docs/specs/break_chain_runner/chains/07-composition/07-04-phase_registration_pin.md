---
id: 07-04
title: "Pin the phase registration"
packages: [tool/agentctl]
tdd: characterize
decisions: [D3, D29]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/phase_registration_test.dart
    cases:
      - "the run scope holds five phases, one of each kind (A5)"
      - "sorted by order the phases are red, green, snap, polish, check at 10, 20, 30, 40, 50 (A5)"
      - "the step pipeline of the run scope holds the phases in that order (A5)"
      - "a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5)"
      - "a strict step without goldens runs no snap gate (A5)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "test(agentctl): pin the phase registration"
---
# 07-04 · Pin the phase registration

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/phase|Phase]] · [[specs/break_chain_runner/notes/chain_run_harness|harness]].

## Goal

The run scope's phases and their order are pinned (A5).

## Do

- `test/chain/presentation/phases/phase_registration_test.dart`, using the harness's `chainRunScope` with the default fakes (`chainFixture` in `setUp`, as the moved slices do).
- Registration cases read `getIt.getAll<Phase>()` and `getIt<StepPipeline>().phases`; compare `runtimeType`s and `order`s with literal lists.
- Run cases drive `chainRun(…).run()` on a one-step chain (`stepFile` with and without `goldens:`) and assert the gate names `FakeGates.calls` records, in order, against a literal list.
- No `lib/` file and no pubspec change.

## Don't

- Don't assert on log text or timings.
- Don't add a fake: use the harness's.
