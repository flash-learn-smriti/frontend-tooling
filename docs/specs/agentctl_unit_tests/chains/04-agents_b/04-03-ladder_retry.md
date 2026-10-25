---
id: 04-03
title: "Ladder: retry, override, gate first"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/ladder_retry_test.dart
    cases:
      - "a retried unit whose halt was a spent ladder launches once, at the last rung, with no diagnosis and the work so far in its brief (A12)"
      - "a retried unit whose gate now passes returns rung 0 without launching (A12)"
      - "the retry is taken once: retryUnit is cleared, so a second failure climbs a fresh ladder (A12)"
      - "a pending override for the key runs the gate before any agent and returns rung 0 (A12)"
      - "with gateFirst the gate runs before any agent and a pass returns rung 0 (A12)"
      - "maxRung 2 with diagnoseLast false runs rungs 1, 1, 2, 2 with no diagnosis and throws a deferrable halt naming rung 2 (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/ladder_retry_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the ladder's retry, override and gate-first paths"
---
# 04-03 · Ladder: retry, override, gate first

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The paths where the ladder runs the gate before, or instead of, an agent are pinned on Ladder
(A12).

## Do

- New file beside 04-01's, same construction and mocks.
- A retry is the store's `retryUnit` set to the key (`u.store.update((s) => s.copyWith(retryUnit:
  …, retryExhausted: true))`) — Preflight sets it on a real run; assert `retryUnit` is null after
  the first climb.
- An override is `RunUnit(gateOverride: …)`, which also sets `pendingOverride`; the gate the
  ladder runs first is `gateRunner.runGate` (stub it passing; the override bookkeeping is
  GateRunner's, 06-01).
- `gateFirst: true` and `maxRung:`/`diagnoseLast:` are climb's named arguments.
- Every case passes on today's code; setups and values come from the cases under **Replaces**.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/preflight_test.dart` "halt memory RETRY=1 after a spent ladder launches once, at the last rung" → case 1 (and 11-02)
- `test/e2e/run/preflight_test.dart` "halt memory RETRY=1 after a spent ladder runs no agent when the gate passes now" → case 2
- `test/e2e/run/preflight_test.dart` "halt memory the unit is retried once: a second halt is a new ladder" → case 3
- `test/e2e/gates/gate_runner_test.dart` "a one-shot gate override skips the halted unit's gate once and records it" → case 4 (and 06-01)
- `test/e2e/phases/green_phase_test.dart` "a human fix after a halt re-runs that phase gate first" → case 5 (and 05-01, smoke)
- `test/e2e/run/preflight_test.dart` "halt memory a commit after the halt clears it and the gate runs" → case 5 (and 11-02)
- `test/e2e/review/finding_fixer_test.dart` "review remediation a finding that cannot be fixed by rung 2 is deferred: its work is discarded, the PR says so, the next finding is processed and the chain finishes" → case 6 (and 08-02)
