---
id: 11-02
title: "Preflight: halt memory"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_halt_memory_test.dart
    cases:
      - "a halt record matching HEAD, tree and step file logs its report, 'nothing changed since this halt' and RETRY=1 and throws HaltRepeated with no GitHub call, keeping the record (A17)"
      - "a halt record whose head no longer matches is stale: preflight goes on and deletes it (A17)"
      - "a stale halt with uncommitted changes and no current.json throws 'uncommitted changes' and keeps the record (A17)"
      - "with retry, a matching halt sets retryUnit to its where and retryExhausted to its exhausted, and preflight deletes the record (A17)"
      - "with retry, a stale halt leaves retryUnit null (A17)"
      - "a damaged halt record is set aside and preflight goes on, leaving chain 02's record alone (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/preflight_halt_memory_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Preflight's halt memory"
---
# 11-02 · Preflight: halt memory

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/preflight_unit|Preflight unit setup]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a re-run treats the last halt — repeat, stale, retried, damaged — is pinned on Preflight
(A17).

## Do

- New file using `PreflightUnit` (11-01) and `happy()`; `PreflightUnit(retry: true)` for the
  retry cases.
- A matching halt: `HaltState.read(u.ws, repo, chain, '01-01/red')` with `git`'s `rev-parse
  HEAD`/`diff HEAD` answers fixed, saved as `HaltRecord(key: '01-01/red', where: '01-01/red',
  reason:, exhausted:, overridable: true, head:, tree:, plan:, report:)` at
  `u.paths.halt('01')`. Stale: answer `rev-parse HEAD` differently after saving.
- Read `retryUnit`/`retryExhausted` from `u.store.value`; "deleted" and "kept" are
  `u.files.exists(u.paths.halt('01'))`; a damaged record is `'{"trunc'`, set aside as
  `halt-01.json.corrupt-*`, and `u.paths.halt('02')` is untouched.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/preflight_test.dart`:

- "halt memory a re-run with nothing changed stops at once, for free" → case 1 (and 10-04)
- "halt memory a commit after the halt clears it and the gate runs" → case 2 (and 04-03)
- "halt memory an edit to a file the halt left dirty is a change" → case 3 (and 09-05)
- "halt memory RETRY=1 runs again, and clears the halt", "halt memory RETRY=1 after a spent ladder launches once, at the last rung" → case 4 (and 04-03)
- "halt memory RETRY=1 over a commit starts the ladder from rung 1" → case 5
- "halt memory a damaged halt file is set aside and the run goes on" → case 6 (and `test/state_file_test.dart` "readJson a truncated file is quarantined and read as absent")
- "halt memory a halt of another chain is left alone" → case 6
