---
id: 04-02
title: "Ladder: the last rung and resuming"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/ladder_halts_test.dart
    cases:
      - "differing failures run two attempts on each of five rungs, diagnose once before rung 5 and pass its notes to rung 5's brief, then throw an exhausted, deferrable 'still fails after the last rung (rung 5)' (A12)"
      - "a role with max_rung 2 diagnoses before rung 2, runs rungs 1, 1, 2, 2 and throws exhausted naming rung 2 (A12)"
      - "a role with start 3 and max 3 runs two attempts on rung 3 and never diagnoses (A12)"
      - "a warm in-progress record of the key and role resumes its session with the interrupted prompt at the record's rung and attempt before any fresh attempt (A12)"
      - "a cold record starts a fresh session at the record's rung and attempt, its brief carrying the work so far (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/ladder_halts_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the ladder's last rung and its resume"
---
# 04-02 · Ladder: the last rung and resuming

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How the ladder ends — the diagnosis, the last rung, `max_rung` — and how it picks up an
interrupted session are pinned on Ladder (A12).

## Do

- New file beside 04-01's, same construction and mocks.
- `max_rung` and `start` come from `RunUnit(ladder: LadderConfig(…))` roles, as the ladder
  config test (`test/chain/domain/entities/ladder_config_test.dart`) builds them.
- Warm and cold records: `InProgress.save(u.paths.inProgress, …, files: u.files)` saved 2 and
  20 minutes before `u.clock.now()`; stub `agents.warm` to match, and `agents.freshSession` to
  return a new spec; verify the reason `'when the previous run ended'`.
- The thrown `Halt` (`lib/src/orchestrator/repo.dart`) is asserted on `reason`, `exhausted`,
  `overridable` and `deferrable`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/agents/ladder_test.dart` unless named:

- "five failed rungs halt with a report and label the PR", "the ladder failures that differ each time climb every rung, with the diagnosis before the last" → case 1 (the report and label: 09-07)
- "the ladder a role with max_rung 2 halts after rung 2" → case 2
- "the ladder a ladder of one rung runs no diagnosis" → case 3
- `test/e2e/agents/agent_launcher_test.dart` "a crash mid-agent resumes the same session on the next run", "resuming only while the cache is warm a record 2 minutes old resumes its session" → case 4
- `test/e2e/agents/agent_launcher_test.dart` "resuming only while the cache is warm a record 20 minutes old starts a new session at the same rung" → case 5
