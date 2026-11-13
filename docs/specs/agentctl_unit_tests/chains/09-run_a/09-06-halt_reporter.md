---
id: 09-06
title: "HaltReporter: infra, crash, interrupt"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/halt_reporter_test.dart
    cases:
      - "infraHalt of a failed gh command is an infra Halt 'GitHub unreachable' whose details name the command, the retry window and the last error (A16)"
      - "infraHalt of a failure that is not a gh command is 'network unreachable' (A16)"
      - "crashHalt writes the error and the stack to a crash log in the state dir and returns an infra Halt 'orchestrator error: StateError: boom' naming that file (A16)"
      - "crashHalt whose log cannot be written still returns the infra halt, naming the path it could not write (A16)"
      - "recordInterrupt called twice writes one interrupted ledger row keyed by the current key and sets the status interrupted (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/halt_reporter_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for HaltReporter's infra, crash and interrupt halts"
---
# 09-06 · HaltReporter: infra, crash, interrupt

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How an outage, a crash and an interrupt become a halt or a record is pinned on HaltReporter
(A16).

## Do

- `halt_reporter_test.dart`: HaltReporter (`lib/src/chain/presentation/run/halt_reporter.dart`,
  constructor :29) from a `RunUnit`'s `ctx`, `store`, `ws`, `paths`, `ledger`, `status`, `clock`;
  `repo` a MockRepo, `github` a FakeGitHub, `support` a real `RunSupport(…, infra:
  InfraRetry(clock: u.clock))`, `records` a `MockRunRecords`, `reporter` a MockGitHubReporter.
- The crash log path is `<state dir>/crash-<UTC stamp with ':' as '-'>.log` from `u.clock`; read
  it from `u.files`. An unwritable path: create a directory entry at that path in `u.files` first
  (`crashHalt` ignores the write's `Either`).
- Status is read with `StatusFile.load(u.paths.status, files: u.files)`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't pin `reportHalt` here; 09-07 does.

## Replaces

From `test/e2e/run/halt_reporter_test.dart`:

- "infrastructure failures GitHub unreachable while posting the review halts as infrastructure" → case 1 (and 09-07, 10-03)
- "infrastructure failures the preflight PR lookup failing is reported, not thrown" → case 2 (and 09-07, 10-03)
- "infrastructure failures an unexpected exception becomes a halt with a crash log" → case 3 (and 10-03)
- "infrastructure failures a crash log that cannot be written still reports the crash" → case 4
- "an interrupt is recorded and leaves the in-progress record" → case 5 (and 10-04)
