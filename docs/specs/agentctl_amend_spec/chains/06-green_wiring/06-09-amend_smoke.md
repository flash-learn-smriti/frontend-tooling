---
id: 06-09
title: "Smoke flow: a spec_wrong ruling amends and the chain finishes"
packages: [tool/agentctl]
tdd: characterize
decisions: [D6, D18]
read: []
tests:
  - file: tool/agentctl/test/e2e/amend_test.dart
    cases:
      - "a spec_wrong ruling with a valid amendment commits amend, red-fix and green and the chain finishes (A2, A4)"
      - "the amended step file is committed and the amended issue is posted (A3)"
exemplar: tool/agentctl/test/e2e/test_dispute_test.dart
verify:
  - "cd tool/agentctl && dart test test/e2e/amend_test.dart"
commit: "test(agentctl): smoke flow of an amended spec"
---
# 06-09 · Smoke flow

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]].

## Goal

The pieces hold together on a real git worktree. The amendment is committed before any agent
runs over it, the protected-path check stays quiet, and the reloaded step reaches the red-fix,
green and check (A2, A3, A4).

## Do

- `test/e2e/amend_test.dart`, a new file, copying `test/e2e/test_dispute_test.dart`'s harness
  (`chainRun`, `FakeRunner`, `FakeGates`, `FakeGitHub`):
  - the implementer disputes once;
  - the arbiter returns `spec_wrong`;
  - the plan-amender returns `amended`, with the step file's content where `- A thing.` became
    `- Another thing.`;
  - the test-writer's red-fix and the implementer's second attempt pass.
- Assert the first four of the step's phases, in commit order (`take(4)`), are `red`, `amend`,
  `red-fix` and `green`; polish, check and done follow.
- Assert the committed step file holds `- Another thing.`, and that `FakeGitHub` posted an issue
  whose title contains `Spec amended in`.

## Don't

- Don't change any `lib/` file: a failing case is a bug to plan a fix for, not to patch here.
- Don't add cases beyond the two: the unit steps pin the rest.
