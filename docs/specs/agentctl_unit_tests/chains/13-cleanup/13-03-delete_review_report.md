---
id: 13-03
title: "Delete the review and report end-to-end files"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D3, D26]
read: []
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review test/chain/presentation/report test/e2e"
commit: "test(agentctl): delete the review and report end-to-end files"
---
# 13-03 · Delete the review and report end-to-end files

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]] · [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

The review and report end-to-end files are gone, and every case they held has a named replacement (A25).

## Do

- First `just step-deps TOPIC=agentctl_unit_tests STEP=13-03`.
- In `tool/agentctl/test/e2e/`, `git rm` report/github_reporter_test.dart review/finding_fixer_test.dart review/review_pipeline_test.dart review/review_poster_test.dart review/skeptic_test.dart.
- Check every row below: each replacement case exists under its step's test file
  (`grep -rF` the name). A missing one is a finding: add it by hand before deleting.
- Remove any `test/e2e/{review,report}/` directory left empty, and any helper in
  `test/support/chain_run_harness.dart` no test uses any more (D26).
- Paste the table below into the PR body, as the record A25 asks for.

## Don't

- Don't delete a smoke file (`test/e2e/*_test.dart` added in 12-03 and 12-04) or a unit test.
- Don't delete a file whose table has a row without a replacement.

## Replaces


### `test/e2e/report/github_reporter_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| the board a board missing Draft stops preflight before any GitHub write (A23) | 11-06 "a board whose check fails stops preflight with a GateError before any GitHub call or branch switch (A16)" |
| the board a run without a board makes no board calls | 08-05 "with no board syncGitHub still ticks the checklist and deletes needs-sync (A16)" |
| the board actuals the In-review wrap-up writes actual_days and steps_per_day_actual and comments on the feature issue (A45) | 10-02 "on the last chain with a start commit 60 hours earlier and 25 planned steps, requirements.md gets actual_days 2.5 and steps_per_day_actual 10.0 and the feature issue one drift comment (A16)" |
| the board actuals without a start commit the wrap-up writes no actuals | 10-02 "without a start commit no actuals are written and the issue gets no comment (A16)" |
| the board preflight leaves the chain PR out of the feature's milestone (A28) | 11-06 "with chain issue 11, preflight links the PR on feat-topic with 'Closes #11' and moves card 11 to In progress, with no card for the PR and no milestone (A16)" |
| the board preflight links the chain PR to its issue and moves the issue's card to In progress, leaving the PR off the board | 11-06 "with chain issue 11, preflight links the PR on feat-topic with 'Closes #11' and moves card 11 to In progress, with no card for the PR and no milestone (A16)" |
| the board preflight moves a PR stranded on the default branch back to its base | 11-06 "a found chain PR whose base is the default branch is retargeted to the feature branch (A16)" |
| the board preflight moves the card to In progress (A28) | 11-06 "the feature issue 7 named in requirements.md gets its card moved to In progress (A16)" |
| the board the chain PR names the feature PR it rolls up into | 08-05 "renderBody says 'Closes #11' for chain issue 11 and carries the stack line (A16)"; 11-06 "a feature PR into dev makes the stack line 'Targets `feat-topic` · feature PR #20' (A16)" |
| the board the last chain's wrap-up marks the feature PR ready, the bottom of the stack | 10-02 "when every other chain is ready, wrap-up marks the feature PR ready and moves the feature card to In review (A16)" |
| the board the last chain's wrap-up moves the card to In review (A29) | 10-02 "when every other chain is ready, wrap-up marks the feature PR ready and moves the feature card to In review (A16)" |
| the board wrap-up leaves the card In progress while another chain is not ready (A29) | 10-02 "while another chain's PR is a draft, wrap-up leaves the feature PR a draft and the feature card where it is (A16)" |
| the board wrap-up leaves the feature PR a draft while another chain is not ready | 10-02 "while another chain's PR is a draft, wrap-up leaves the feature PR a draft and the feature card where it is (A16)" |
| the board wrap-up moves the chain issue to In review, leaves its PR off the board and ticks every step in the issue | 08-05 "syncGitHub ready for review ticks this chain's done steps in the chain issue and moves that issue's card to In review, never the PR's (A16)" |

### `test/e2e/review/finding_fixer_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a correctness finding in a test file asks for no new test | 08-01 "a convention finding in lib/ and a spec finding in test/ get no --require-new-test and no new-test paragraph (A15)" |
| confirmed review findings are posted and fixed by one fixer run | 08-01 "a passing climb commits 'fix(topic): review finding S1' with the title as body and phase review-fix, review, finding and rung trailers (A15)"; 08-03 "every unsettled confirmed finding goes to the fixer in order and refuted ones never; the review commit body counts confirmed, refuted and deferred, then GitHub is synced as running (A15)"; 08-03 "an unposted review is posted once and saved as posted; a posted one is not posted again (A15)" |
| review remediation a convention finding is not asked for a new test | 08-01 "a convention finding in lib/ and a spec finding in test/ get no --require-new-test and no new-test paragraph (A15)" |
| review remediation a correctness finding in lib/ goes to one fixer that must add a test | 08-01 "a correctness finding in packages/demo/lib climbs one fixer on review/spec/S1-fix with the review max rung, no last diagnosis and a quick gate requiring a new test in packages/demo, and the brief asks for a test that fails without the fix (A15)" |
| review remediation a finding that cannot be fixed by rung 2 a reply that cannot be sent does not fail the chain | 08-02 "replyDeferred logs a GateError from the reply and leaves the finding unreplied and unsaved (A15)"; 08-02 "replyDeferred rethrows an InfraFailure from the reply (A15)"; 08-05 "renderBody lists a deferred finding under Deferred findings with its title, file and line and reason, and leaves a fixed one out (A16)" |
| review remediation a finding that cannot be fixed by rung 2 is deferred: its work is discarded, the PR says so, the next finding is processed and the chain finishes | 04-03 "maxRung 2 with diagnoseLast false runs rungs 1, 1, 2, 2 with no diagnosis and throws a deferrable halt naming rung 2 (A12)"; 08-02 "a deferrable Halt discards the attempt: ls-tree of packages, apps and pubspec.lock, restore of those entries from HEAD, then clean of packages and apps (A15)"; 08-02 "a deferral commits 'chore(topic): defer review finding S1' with the title and the reason as body and phase review-defer, and records a deferred row with the reason (A15)"; 08-02 "a deferral saves the finding deferred with the reason, ensures agent:deferred, replies 'Not fixed by the agent' with the reason and saves it replied (A15)"; 08-03 "every unsettled confirmed finding goes to the fixer in order and refuted ones never; the review commit body counts confirmed, refuted and deferred, then GitHub is synced as running (A15)"; 08-03 "an unposted review is posted once and saved as posted; a posted one is not posted again (A15)"; 08-05 "syncGitHub ready for review with a deferred finding adds agent:ready and agent:deferred and removes agent:running and agent:halted (A16)"; 08-05 "renderBody lists a deferred finding under Deferred findings with its title, file and line and reason, and leaves a fixed one out (A16)" |
| review remediation a finding that cannot be fixed by rung 2 is not attempted again by a re-run | 08-03 "a finding with a review-fix or review-defer commit of the stage is not fixed again, and a deferred unreplied one is answered (A15)" |
| review remediation a finding that cannot be fixed by rung 2 two agents disputing the gate in a row defer it too | 08-02 "a deferral saves the finding deferred with the reason, ensures agent:deferred, replies 'Not fixed by the agent' with the reason and saves it replied (A15)" |
| review remediation a finding that cannot be fixed by rung 2 with nothing else to fix, runs no chain gate after the review | 08-03 "with only deferrals no chain gate runs and the review commit has no rung trailer (A15)" |
| review remediation a finding with remove_tests passes the names to the gate in a file the sandboxed gate can read | 08-01 "remove_tests are written as JSON to the finding's allow-removed file, which the gate gets as --allow-removed and the brief names test by test (A15)" |
| review remediation a finding without remove_tests gets no --allow-removed | 08-01 "without remove_tests no allow file is written and the gate has no --allow-removed (A15)" |
| review remediation halts that are not deferred a protected path written by a fixer still halts | 08-01 "a non-deferrable Halt or a StateError from the climb, or a Halt from the commit, propagates with no restore, no ledger row and no reply (A15)"; 09-02 "requireProtected throws a Halt 'a protected path was modified' at the key, with the step, whose details list each change (A17)" |
| review remediation halts that are not deferred a secret in a fixer's change still halts | 08-01 "a non-deferrable Halt or a StateError from the climb, or a Halt from the commit, propagates with no restore, no ledger row and no reply (A15)" |
| review remediation halts that are not deferred an infrastructure failure while a fixer works still halts | 08-01 "a non-deferrable Halt or a StateError from the climb, or a Halt from the commit, propagates with no restore, no ledger row and no reply (A15)" |

### `test/e2e/review/review_pipeline_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a human commit on a halted review finding resolves it | 08-03 "a confirmed finding whose last commit is a human one is resolved by hand: no fixer, the chain gate runs and its rung is the review commit's rung trailer (A15)" |
| the quality review has the chain diff inlined | 07-02 "qualityBatches asks git for the changed names since the base excluding generated files and lockfiles, and two files with 30000-character diffs make two batches (A15)"; 07-02 "diffOf fences the diff of the files since the base and cuts one over the cap with a pointer to the rest (A15)"; 08-04 "the quality review launches quality-reviewer review/quality/B<n> per batch, each brief with that batch's diff, skipping reviewed batches (A15)" |
| the spec review resumes at the step whose review halted | 07-01 "markReviewed appends the unit; markComplete and markPosted set complete and posted (A15)"; 08-03 "a stage that already has a review commit does nothing (A15)"; 08-04 "a saved state with 01-01 reviewed launches only review/spec/01-02, and save gets the state after each step (A15)" |
| the spec review runs once per step with its diff inlined, skipping characterize steps | 07-01 "addFindings of an outcome with no findings adds none (A15)"; 07-02 "inlineDiff fences a diff up to the inline cap, and a larger one becomes 'Too large to inline' with its fenced --stat (A15)"; 08-04 "the spec review launches spec-reviewer review/spec/<id> only for steps with commits in this chain, skips characterize steps, marks every step reviewed and the book complete (A15)"; 08-04 "a spec-reviewer brief carries the step file's text, the step's inline diff and the later steps' ids and paths (A15)" |

### `test/e2e/review/review_poster_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| the posted review checks itself a finding GitHub lost is posted again | 07-05 "a comment GitHub lost is posted again in a second review, and the finding's comment shows once (A15)" |
| the posted review checks itself a finding lost twice goes into a review body | 07-05 "a comment lost twice goes into a third review's body with its file, line and comment (A15)" |
| the posted review checks itself a finding that shows inline is posted once | 07-05 "a confirmed finding that shows inline is posted once: one review with the summary body and one comment at its file and line (A15)" |
| the posted review checks itself a review that cannot be read back is not posted again | 07-05 "a review that cannot be read back is not posted again; the failure is logged and needs-sync is written (A15)" |
| the posted review checks itself a review with no findings is not read back | 07-05 "a review with no confirmed finding is never read back (A15)" |

### `test/e2e/review/skeptic_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| one skeptic per reviewer run a finding still without a verdict is confirmed, not dropped | 07-04 "a finding still without a verdict after the retry is confirmed with reasoning 'no verdict returned' (A15)"; 08-03 "every unsettled confirmed finding goes to the fixer in order and refuted ones never; the review commit body counts confirmed, refuted and deferred, then GitHub is synced as running (A15)" |
| one skeptic per reviewer run a finding without a verdict gets one more skeptic | 07-04 "a finding left without a verdict gets one retry launch carrying only its id, and that verdict is applied (A15)" |
| one skeptic per reviewer run a group over skeptic_batch is split in order | 07-01 "addFindings numbers new findings after the existing ones with the prefix and sets each one's source (A15)"; 07-03 "with skeptic_batch 8, ten findings of one step launch S1 to S8, then S9 and S10 as review/spec/01-01-skeptic-2 (A15)" |
| one skeptic per reviewer run a halt between groups resumes at the next unchallenged group | 07-03 "challenged findings are skipped, and with every finding challenged there is no launch (A15)"; 07-04 "save gets the book after each launch, so the first group's verdicts are saved when the second launch throws (A15)" |
| one skeptic per reviewer run a quality review of two batches launches a skeptic per batch | 07-02 "qualityBatches asks git for the changed names since the base excluding generated files and lockfiles, and two files with 30000-character diffs make two batches (A15)"; 07-02 "unitDiff of a quality batch B2 is diffOf the second batch, and B0, B9 and Bx give '' (A15)"; 07-03 "quality findings of batches B1 and B2 launch review/quality/B1-skeptic then review/quality/B2-skeptic under 'The diff' (A15)"; 08-04 "findings are added as S<n> with the step as source, or Q<n> with the batch as source (A15)" |
| one skeptic per reviewer run a spec review of two steps, 3 findings and 0, launches one skeptic that gets all three ids and that step's diff | 07-02 "unitDiff of a spec step is the inline diff from its first commit's parent to its last commit, and '' for a step with no commits (A15)"; 07-03 "three unchallenged findings of step 01-01 get one skeptic launch keyed review/spec/01-01-skeptic whose brief lists all three ids and carries that step's diff (A15)"; 08-04 "findings are added as S<n> with the step as source, or Q<n> with the batch as source (A15)" |
| one skeptic per reviewer run a verdict for an id outside the group is ignored | 07-04 "a verdict for an id outside the launched group is logged as ignored and records no row (A15)" |
| one skeptic per reviewer run an old state file with no source is challenged one finding per launch | 07-03 "findings without a source are challenged one per launch with an empty diff (A15)" |
| one skeptic per reviewer run findings of two reviewer runs are never mixed: 2 launches for 6 findings | 07-01 "addFindings numbers new findings after the existing ones with the prefix and sets each one's source (A15)"; 07-03 "findings of steps 01-01 and 01-02 get two launches in step order, each brief with only its own ids and its own diff (A15)" |
| one skeptic per reviewer run records one verdict per finding in the ledger | 07-01 "put replaces the finding with the same id, keeps the others in order and returns the new one (A15)"; 07-04 "each verdict sets refuted, the skeptic's reasoning and challenged on its finding and records a verdict row in finding order (A15)" |
