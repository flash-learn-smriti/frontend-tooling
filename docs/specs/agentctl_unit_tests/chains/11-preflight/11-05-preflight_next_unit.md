---
id: 11-05
title: "Preflight: the next unit and overrides"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_next_unit_test.dart
    cases:
      - "preflight logs the next unit and returns true (A17)"
      - "this chain's current.json for a key that is not the next unit throws naming the interrupted phase and the next unit (A17)"
      - "a chain PR already found is reused, not opened again (A17)"
      - "a valid override deletes the halt record and becomes the pending override (A17)"
      - "a re-run with an override for the halted unit does not stop as nothing changed (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/preflight_next_unit_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Preflight's next unit and overrides"
---
# 11-05 · Preflight: next unit and overrides

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/preflight_unit|Preflight unit setup]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Where a run resumes, whether it reuses its PR, and how an override is taken in are pinned on
Preflight (A17).

## Do

- New file using `PreflightUnit` and `happy()`.
- Next unit: with the default plan and no commits but the start one, the log holds
  `next: 01-01/red` (the exact text in `preflight.dart`); a `current.json` keyed
  `01-02/green` throws (copy the message's shape from `preflight.dart`).
- A found PR is `FakeGitHub.prs['feat-topic--01']`; `createPr` is not in `FakeGitHub.calls`.
- Override: `PreflightUnit(gateOverride: GateOverride('01-01/red', 'flaky'))` with a
  matching, overridable halt record (as 11-02 builds it): preflight returns true, the record is
  gone, `u.store.value.pendingOverride` is the override, and no `HaltRepeated` is thrown.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/preflight_test.dart` "the next unit of a format 3 plan whose 01-01 declares a version preflight names 01-01/deps as the next unit of a step that declares version: (A5)" → case 1 (and 09-01)
- `test/e2e/gates/gate_runner_test.dart` "a one-shot gate override skips the halted unit's gate once and records it" → case 4 (and 06-01)
- `test/e2e/gates/gate_runner_test.dart` "a one-shot gate override does not stop at a halt that a re-run would repeat" → case 5
- cases 2 and 3 pin the resume and PR checks every end-to-end re-run passed.
