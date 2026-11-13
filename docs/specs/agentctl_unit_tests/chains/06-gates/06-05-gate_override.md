---
id: 06-05
title: "GateOverride"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/orchestrator/gate_override_test.dart
    cases:
      - "a blank or whitespace reason is refused with 'an override needs a reason' (A14)"
      - "chain-gate and 01-01/snap are refused naming the key, while 01-01/red, green, polish and check pass that check (A14)"
      - "with no halt on record the override is refused with 'no halt on record for 01-01/red' (A14)"
      - "a halt about 01-01/red refuses an override of 01-01/green, naming 01-01/red (A14)"
      - "a halt that is not overridable is refused as not a gate verdict (A14)"
      - "an overridable halt of the same key has no problem; require throws a GateError with the problem otherwise, and the reason's whitespace is collapsed (A14)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/gate_override_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for GateOverride"
---
# 06-05 · GateOverride

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

When a one-shot override is allowed is pinned on GateOverride, which has no test today (A14).

## Do

- `test/orchestrator/gate_override_test.dart`: `GateOverride` (`lib/src/orchestrator/gate_override.dart`)
  and its `problem`/`require` against a `HaltRecord` built directly (no file): key, `where`,
  `overridable`. Read the exact refusal texts from `gate_override.dart`.
- Pure: no `RunUnit`, no mocks.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/gates/gate_runner_test.dart`:

- "a one-shot gate override is an error without a reason" → case 1
- "a one-shot gate override is never allowed for the chain gate or a snap" → case 2
- "a one-shot gate override is an error without a halt for that unit" → cases 3, 4
- "a one-shot gate override is not allowed over a halt that no gate verdict caused", "a one-shot gate override is not allowed over a scope halt" → case 5 (and 05-06, 09-04)
- case 6 pins the accepting path the end-to-end override runs went through.
