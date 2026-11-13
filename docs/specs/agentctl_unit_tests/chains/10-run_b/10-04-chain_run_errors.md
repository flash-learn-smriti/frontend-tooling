---
id: 10-04
title: "ChainRun: errors, interrupts, sync"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/chain_run_errors_test.dart
    cases:
      - "a GateError thrown by preflight is rethrown and no halt is reported (A17)"
      - "a GateError after preflight is reported as a halt at where with its message, not infra, and run returns 1 (A17)"
      - "HaltRepeated returns 1 and reports nothing (A17)"
      - "an Interrupted is rethrown and reports nothing, and run_end is recorded without an exit (A17)"
      - "an error while the supervisor is stopping is rethrown, not reported (A17)"
      - "with needs-sync present the run syncs GitHub as running after preflight and before the first step; without it, it does not (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/chain_run_errors_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for ChainRun's errors, interrupts and sync"
---
# 10-04 · ChainRun: errors and interrupts

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Which errors ChainRun reports, rethrows or swallows, and its start-of-run sync, are pinned (A17).

## Do

- New file beside 10-03's, same construction; the supervisor cases use
  `RunUnit(supervisor: <a MockSupervisor>)` (add it; `Supervisor` is in
  `lib/src/orchestrator/supervisor.dart`) whose stopping flag is stubbed.
- `HaltRepeated` is the class at the end of `preflight.dart`; `Interrupted` is the supervisor's
  (find it beside `Supervisor`).
- needs-sync is the file `paths.dart` names, written into `u.files` before `run`; verify
  `reporter.syncGitHub('running')` ran after `preflight` and before the first `pipeline.run`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/halt_reporter_test.dart` unless named:

- "infrastructure failures a GateError before the PR exists still reaches the caller" → case 1
- "infrastructure failures an error for a human mid-run is a halt too, not an infra one" → case 2
- `test/e2e/run/preflight_test.dart` "halt memory a re-run with nothing changed stops at once, for free" → case 3 (and 11-02)
- "an interrupt is recorded and leaves the in-progress record" → case 4 (and 09-06)
- "infrastructure failures the next run starts with a sync when the last one left work undone" → case 6
- case 5 pins the supervisor path the interrupt case went through.
