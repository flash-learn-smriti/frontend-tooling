---
id: 07-07
title: "Smoke flow: red and check disputes amend the step and the chain finishes"
packages: [tool/agentctl]
tdd: characterize
decisions: [D19, D18]
read: []
tests:
  - file: tool/agentctl/test/e2e/gate_amend_test.dart
    cases:
      - "a check-gate dispute over an unlisted file amends files: and the step finishes (A30)"
      - "a red-gate dispute over already-passing cases amends passes_at_red: and the step finishes (A30)"
exemplar: tool/agentctl/test/e2e/test_dispute_test.dart
verify:
  - "cd tool/agentctl && dart test test/e2e/gate_amend_test.dart"
commit: "test(agentctl): smoke flow of an amended gate dispute"
---
# 07-07 · Gate smoke flow

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] · [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]].

## Goal

The gate path holds together on a real git worktree: the amend commit lands while the phase's
work is uncommitted, and the re-run gate passes on the amended step (A30).

## Do

- `test/e2e/gate_amend_test.dart`, a new file, copying `test/e2e/test_dispute_test.dart`'s
  harness: `chainRun` and its fake runner, gates and GitHub.
- Check case: the check gate first reports `outside_files` with one path, the fixer returns
  `test_dispute`, the arbiter `spec_wrong`, and the plan-amender adds the path to `files:`; the
  next check gate passes. Script `FakeGates` as `script['check'] = [false, false]` with
  `failure['check'] = {'outside_files': [...]}`: the phase's own run, then the arbiter's; the
  gate-first re-run passes by default. Assert the step's phases in commit order end in `amend`,
  `check-fix`, `done`, and the committed step file lists the path.
- Red case: the red gate first reports one case under `already_passing`, the test-writer disputes,
  the arbiter rules `spec_wrong`, and the plan-amender adds the case to `passes_at_red:`; the next
  red gate passes. Script `script['red'] = [false]` with `already_passing`; the test-writer
  disputes on its first launch, since an arbitrated dispute returns before the gate runs. Assert
  the first two phases are `amend` and `red`.

## Don't

- Don't change any `lib/` file: a failing case is a bug to plan a fix for, not to patch here.
- Don't add cases beyond the two: the unit steps pin the rest.
