---
id: 09-05
title: "RunRecords, Repo scope halt, halt state"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/run_records_test.dart
    cases:
      - "reviewState is null with no file, and with a damaged one, which is set aside (A17)"
      - "disputes of a damaged disputes file is empty (A17)"
      - "saveDisputes keeps other chains' entries and disputes reads back this chain's (A17)"
      - "reviewTallies gives raised, refuted, fixed and deferred per saved stage and skips a stage with no file (A17)"
  - file: tool/agentctl/test/orchestrator/repo_test.dart
    cases:
      - "a commit with a change outside its scope and no step trailer halts at its phase with no step (A17)"
  - file: tool/agentctl/test/orchestrator/halt_memory_test.dart
    cases:
      - "HaltState.read's tree changes when the uncommitted diff changes (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/run_records_test.dart test/orchestrator/repo_test.dart test/orchestrator/halt_memory_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for RunRecords, Repo's scope halt and HaltState"
---
# 09-05 · RunRecords, Repo, HaltState

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The run's state files, a commit-scope halt and the halt fingerprint are pinned without a
repository (A17).

## Do

- `run_records_test.dart`: RunRecords (`lib/src/chain/presentation/run/run_records.dart`,
  constructor :16), all real over a `RunUnit`'s memory store; a damaged file is `'{"trunc'`; a set
  aside file is matched with `startsWith('<name>.corrupt-')` (its stamp uses the system clock).
- `repo_test.dart`: `Repo(ws, git: <MockGitRepositoryInterface>)` (`lib/src/orchestrator/repo.dart`)
  whose `uncommitted` lists `A packages/demo/lib/stray.dart`; `commit(subject:, trailers:
  {'Phase': 'review', 'Step': ''}, scope: CommitScope(allowed: (p) => false))` throws a `Halt`
  with `where` `review` and `step` `''`.
- `halt_memory_test.dart`: `HaltState.read(ws, repo, chain, key)` (in
  `lib/src/orchestrator/halt_memory.dart`) with a MockRepo whose `gitRepository` is a
  MockGitRepositoryInterface: two reads whose `git diff HEAD` answers differ give different
  trees, and the same answer gives the same tree.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/agents/budget_guard_test.dart` "state files that survive a crash a corrupt review state makes the run redo that review" → records case 1
- `test/e2e/agents/budget_guard_test.dart` "state files that survive a crash a corrupt disputes file is read as none" → records case 2
- `test/e2e/agents/budget_guard_test.dart` "state files that survive a crash a damaged bench file is read as none" → `test/state_file_test.dart` "readJson a truncated file is quarantined and read as absent"
- `test/e2e/agents/budget_guard_test.dart` "state files that survive a crash a damaged ledger line does not stop the run" → `test/orchestrator/ledger_test.dart` "Ledger rows rows skips a half-written last line and counts it in skippedLines (A10)"
- `test/e2e/run/wrap_up_test.dart` "run telemetry a commit-scope halt of a phase with no step names the phase" → repo case
- `test/e2e/run/preflight_test.dart` "halt memory an edit to a file the halt left dirty is a change" → halt state case (and 11-02)
- records cases 3, 4 back the dispute budget (05-04) and the wrap-up note (10-01).
