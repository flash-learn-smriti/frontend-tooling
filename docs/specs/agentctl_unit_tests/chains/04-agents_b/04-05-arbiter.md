---
id: 04-05
title: "Arbiter"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/arbiter_test.dart
    cases:
      - "workSoFar lists the diff stat, the untracked files outside .agent/ and the fenced diff under Work so far (A12)"
      - "workSoFar with a diff over the cap says where it was cut and names the files not shown (A12)"
      - "diagnose runs the diagnostician as '<key>/diagnosis' and returns its notes (A12)"
      - "agentReport quotes the summary and notes under 'What the last agent reported' and is empty without them (A12)"
      - "arbitrate runs the t gate on the disputed test file as '<id>/green/arbiter' and puts that run's output in the arbiter's brief (A12)"
      - "a dispute with no test file, or one the step does not own, runs the step's own test files (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/arbiter_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the Arbiter"
---
# 04-05 · Arbiter

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The arbiter's evidence — the work so far, the diagnosis, the disputed test's own run — is pinned
on Arbiter, which has no test today (A12).

## Do

- `test/chain/presentation/agents/arbiter_test.dart`: Arbiter
  (`lib/src/chain/presentation/agents/arbiter.dart`, constructor :25) from a `RunUnit`'s `ctx`,
  `store`, `ws`; `git` a MockGitRepositoryInterface whose `out` is stubbed per argument list
  (`diff --stat`, `diff`, `ls-files --others --exclude-standard`; mocktail compares lists
  deeply); `agents` a MockAgentLauncher (`runFixed`); `gateRunner` a MockGateRunner.
- `arbitrate` reads the step file through `stepContext`: `u.seed(u.step('01-01'))` first. Its
  test files are the step's `tests:` (`packages/demo/test/answer_01_01_test.dart`).
- The cut case uses a diff longer than the cap `workSoFar` applies (read it from the code) and
  two files.
- `agentReport` is static: call `Arbiter.agentReport(outcome)` directly.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/agents/ladder_test.dart` "a failed gate is retried by a fresh session with the failure and the work so far" → case 1 (and 04-01)
- `test/e2e/agents/agent_launcher_test.dart` "the context floor a diff cut at the cap names the files that were cut off" → case 2
- `test/e2e/agents/ladder_test.dart` "the ladder failures that differ each time climb every rung, with the diagnosis before the last" → case 3 (and 04-02)
- `test/e2e/run/halt_reporter_test.dart` "what a halt report carries a spent ladder reports what the last agent said", "what a halt report carries two disputing agents in a row are quoted in the halt" → case 4
- `test/e2e/phases/green_phase_test.dart` "test disputes the arbiter's brief holds the disputed test's own output" → case 5
- `test/e2e/phases/green_phase_test.dart` "test disputes a dispute without a test file runs the step's test files", "test disputes a file the step does not own is replaced by its test files" → case 6
