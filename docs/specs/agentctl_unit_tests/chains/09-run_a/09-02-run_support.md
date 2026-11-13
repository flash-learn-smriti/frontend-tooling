---
id: 09-02
title: "RunSupport"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/run_support_test.dart
    cases:
      - "requireProtected throws a Halt 'a protected path was modified' at the key, with the step, whose details list each change (A17)"
      - "requireProtected asks for the protected changes with the run's selfHosting and returns when there are none (A17)"
      - "sleep writes status sleeping with chain, key and the time it sleeps until, then sleeps that long on the clock (A17)"
      - "display of a write that throws a GateError returns false, logs that it could not update, and writes needs-sync (A17)"
      - "display runs the write inside the display budget and returns true, leaving needs-sync absent (A17)"
      - "markGatePhase writes the gate's in-progress record through ws.files (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/run_support_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for RunSupport"
---
# 09-02 · RunSupport

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The run's protected-path check, sleep, display budget and gate marker are pinned on RunSupport
(A17).

## Do

- `run_support_test.dart`: RunSupport (`lib/src/chain/presentation/run/run_support.dart`,
  constructor :21) from a `RunUnit`'s `ctx` (`selfHosting: true` for case 2), `store`, `ws`,
  `paths`, `status`, `clock`; `repo` a MockRepo (`protectedChanges`), `infra` a real
  `InfraRetry(clock: u.clock)`.
- Status is read with `StatusFile.load(u.paths.status, files: u.files)`; `sleep` is verified by
  `u.clock.slept` and `now()`.
- `display` takes a label and a write closure; a GateError in it leaves needs-sync in
  `u.files` (the path is in `paths.dart`). "Inside the display budget": the closure runs with
  `InfraRetry.display`'s zone tag set — assert it as `FakeGitHub.displayed` does (read
  `test/support/fake_github.dart`).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/run_support_test.dart` "protected paths an agent that modifies the justfile halts", "protected paths a gate that modifies run.sh halts before the next gate" → case 1 (and 03-04, 06-02)
- `test/e2e/chain_run_test.dart` "self hosting end to end a self-hosted run halts when an agent edits justfile (A8)" → case 2 (and `test/self_hosting_paths_test.dart` "isProtectedPath keeps tool/agentctl/analysis_options.yaml, tool/check_import_boundaries.sh and justfile protected under the flag (A8)")
- `test/e2e/run/run_support_test.dart` "the status file says sleeping, and until when, during a usage-limit sleep" → case 3 (and 03-03)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures display writes that fail never stop the run; the next sync fixes them", "infrastructure failures three failed editPr calls leave the final body right" → case 4 (and 08-05)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures only display writes run with the short budget" → case 5 (and 07-05)
- `test/e2e/phases/snap_phase_test.dart` "a step that declares goldens the in-progress and halt records go through ws.files" → case 6 (and 09-07)
- `test/e2e/review/finding_fixer_test.dart` "review remediation halts that are not deferred a protected path written by a fixer still halts" → case 1 (and 08-01)
