---
id: 09-07
title: "HaltReporter: reportHalt"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/halt_reporter_report_test.dart
    cases:
      - "a halt a human must fix deletes current.json and saves the chain's halt record with the current key, where, reason, exhausted, overridable, the report and the halt state (A16)"
      - "an infra halt keeps current.json and saves no halt record (A16)"
      - "reportHalt records a halt ledger row and writes the run note to the state dir (A16)"
      - "with a PR, reportHalt comments the report followed by the collapsed telemetry and syncs GitHub as halted at where (A16)"
      - "with no PR, reportHalt makes no GitHub call and no sync (A16)"
      - "a comment that fails is logged, needs-sync is written, the status ends halted and reportHalt returns (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/halt_reporter_report_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for HaltReporter.reportHalt"
---
# 09-07 · HaltReporter: reportHalt

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What a halt leaves behind — the record, the ledger row, the note, the PR comment — is pinned on
`HaltReporter.reportHalt` (A16).

## Do

- New file beside 09-06's, same construction. `repo.templates` returns a real `Templates(u.ws)`
  with `tool/agentctl/templates/{halt-report,halt-report-infra,cost-report,commit}.md` copied
  into `u.files` from the package (read the real files); `repo.gitRepository` returns a
  MockGitRepositoryInterface answering the calls `HaltState.read` makes (`rev-parse HEAD`,
  `diff HEAD`, and the step file's hash).
- The halt record is `u.paths.halt('01')`, read with `HaltRecord.load(…, files: u.files)`; the
  run note is `u.paths.runNote(…)` (see `paths.dart`).
- `reportHalt` writes the report to stdout too: wrap the call in
  `IOOverrides.runZoned(stdout: …)` only if the output bothers the test run.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/preflight_test.dart` "halt memory a halt is remembered with what it was about", "halt memory a halt that is not a spent ladder is not exhausted" → case 1 (and 03-01, 04-02)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures a halt that a human must fix still clears the in-progress record" → case 1
- `test/e2e/phases/check_phase_test.dart` "a check that reports pubspec_edits halts the step without a fixer (A9)" → case 1 (overridable; and 05-06)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures an infrastructure halt keeps the in-progress record", "infrastructure failures a re-run after the outage finishes the chain unchanged" → case 2 (and 11-01)
- `test/e2e/run/preflight_test.dart` "halt memory an infrastructure halt is not remembered" → case 2
- `test/e2e/run/wrap_up_test.dart` "run telemetry a halt writes the run note to the state dir, which no commit holds" → case 3 (and 09-04, 10-03)
- `test/e2e/run/wrap_up_test.dart` "run telemetry a halt posts the launches and gates in a collapsed block of the comment" → case 4 (and `test/run_notes_test.dart` "the halt report appendix collapses the launches and gates tables in a details block")
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures GitHub unreachable while posting the review halts as infrastructure" → case 4 (and 09-06)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures the preflight PR lookup failing is reported, not thrown" → case 5 (and 09-06)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures a halt report survives GitHub being down" → case 6
- `test/e2e/run/run_support_test.dart` "the status file says halted when the chain halts" → case 6
- `test/e2e/agents/ladder_test.dart` "five failed rungs halt with a report and label the PR" → case 4 (and 04-02)
- `test/e2e/phases/snap_phase_test.dart` "a step that declares goldens the in-progress and halt records go through ws.files" → case 1 (and 09-02)
