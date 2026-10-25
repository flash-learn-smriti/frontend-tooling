---
id: 12-04
title: "Smoke: test dispute, self-hosted step"
packages: [tool/agentctl]
tdd: characterize
decisions: [D8, D26]
read: []
files: []
tests:
  - file: tool/agentctl/test/e2e/test_dispute_test.dart
    cases:
      - "a test dispute ruled test_wrong commits a red-fix before green and the chain finishes (A22)"
  - file: tool/agentctl/test/e2e/self_hosted_step_test.dart
    cases:
      - "a self-hosted step on tool/agentctl goes red, green, polish and check and commits its tool/agentctl files (A23)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/e2e/test_dispute_test.dart test/e2e/self_hosted_step_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): smoke flows for a test dispute and a self-hosted step"
---
# 12-04 · Smoke: two flows

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

The last two whole-chain flows stay pinned end to end, one file each (A22, A23).

## Do

- Same harness as 12-03, one case per file.
- Test dispute: the implementer returns a `test_dispute` once and the arbiter rules
  `test_wrong`; assert 01-01's commit phases include `red-fix` before `green`, and exit 0. Take
  it from `test/e2e/phases/green_phase_test.dart` "a test dispute ruled test_wrong commits a
  red-fix, then green".
- Self-hosted step: copy `test/e2e/chain_run_test.dart` "self hosting end to end a self-hosted
  agent step on tool/agentctl goes red, green, polish and check and commits its tool/agentctl
  files (A1, A13)" — `CheckGates`, the trusted root dir, `selfHosting: true` — into the new file
  with this name.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file or `chain_run_harness.dart`; a case that fails is a finding.
- Don't add a second case to either file (A24).
