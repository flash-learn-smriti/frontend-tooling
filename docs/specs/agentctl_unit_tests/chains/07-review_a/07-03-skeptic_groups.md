---
id: 07-03
title: "Skeptic: groups"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/skeptic_test.dart
    cases:
      - "three unchallenged findings of step 01-01 get one skeptic launch keyed review/spec/01-01-skeptic whose brief lists all three ids and carries that step's diff (A15)"
      - "findings of steps 01-01 and 01-02 get two launches in step order, each brief with only its own ids and its own diff (A15)"
      - "quality findings of batches B1 and B2 launch review/quality/B1-skeptic then review/quality/B2-skeptic under 'The diff' (A15)"
      - "with skeptic_batch 8, ten findings of one step launch S1 to S8, then S9 and S10 as review/spec/01-01-skeptic-2 (A15)"
      - "challenged findings are skipped, and with every finding challenged there is no launch (A15)"
      - "findings without a source are challenged one per launch with an empty diff (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/skeptic_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how the skeptic groups findings"
---
# 07-03 · Skeptic: groups

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Which findings each skeptic launch gets, and with which diff, is pinned on Skeptic (A15).

## Do

- `skeptic_test.dart`: Skeptic (`lib/src/chain/presentation/review/skeptic.dart`, constructor :22)
  from a `RunUnit`'s `ctx` (`Budgets(skepticBatch: 8)` for case 4), `store`, `ws`, `ledger`;
  `agents` a MockAgentLauncher (`runFixed` returns a verdict for every id it was given, so no
  retry happens), `diffs` a `MockReviewDiffs` (`unitDiff` returns `'diff of <source>'`),
  `committer` a MockCommitter (`chainBase` → `'base'`).
- Build the ReviewBook from `ReviewState` findings with ids, sources and `challenged` flags;
  `save` is a closure recording each state.
- Read each launch's key, role and brief from the captured `runFixed` arguments.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't pin verdicts here; 07-04 does.

## Replaces

From `test/e2e/review/skeptic_test.dart`:

- "one skeptic per reviewer run a spec review of two steps, 3 findings and 0, launches one skeptic that gets all three ids and that step's diff" → case 1
- "one skeptic per reviewer run findings of two reviewer runs are never mixed: 2 launches for 6 findings" → case 2
- "one skeptic per reviewer run a quality review of two batches launches a skeptic per batch" → case 3
- "one skeptic per reviewer run a group over skeptic_batch is split in order" → case 4
- "one skeptic per reviewer run a halt between groups resumes at the next unchallenged group" → case 5 (and 07-04)
- "one skeptic per reviewer run an old state file with no source is challenged one finding per launch" → case 6
