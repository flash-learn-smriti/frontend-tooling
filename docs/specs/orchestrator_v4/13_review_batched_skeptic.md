---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: tokens
priority: P1
depends_on: []
---
# 13. One skeptic per reviewer run

Read `README.md` in this folder first, then "Chain gate, review and wrap-up" in
`docs/workflow/workflow_chain_run.md`.

## What

All findings from one reviewer run (one step's spec review, or one quality batch) go to a
**single** skeptic session that returns a verdict per finding. Verdicts are recorded.

## Why

- 46 findings went to 46 skeptic sessions: 3.85M tokens, 84k each. Four were refuted (9 %).
- Each session pays the context floor (about 11k tokens per turn before the brief) and re-opens
  the same files a sibling skeptic just read: findings from one reviewer are about one diff.
- Verdicts are not stored anywhere queryable; the 9 % had to be inferred from which findings
  were later fixed.
- `challengeFindings` treats a missing or malformed verdict as **refuted**
  (`v.structured?['refuted'] != false`), so a skeptic that returns nothing silently drops a
  finding.

## How it works

### Grouping

`ReviewState.addFindings` records, on each `Finding`, the reviewer unit it came from
(`source`: the step id for spec, `B1`… for quality). Persist it in `Finding.toJson`; a state
file without it reads as one group per finding (old behaviour).

`challengeFindings` groups the unchallenged findings by `source`, in order, and for each group
of one or more findings launches one skeptic:

- key: `review/<stage>/<source>-skeptic`;
- brief: the findings as a JSON array, each with its `id`; then, for a spec group, the step's
  diff exactly as the reviewer got it (`_inlineDiff`), or for a quality group, `_diffOf` of
  that batch's files; then the existing context and ground rules;
- a group larger than `Budgets.skepticBatch` (`skeptic_batch: 8`) is split in order.

A reviewer that returned no findings gets no skeptic.

### Result

Skeptic schema (`roles.dart`):

```json
{"verdicts": [{"id": "S1", "refuted": true, "reasoning": "…"}]}
```

Applying it:

- a verdict with a known `id`: set `refuted`, `skeptic`, `challenged` as today;
- an `id` not in the group: ignored and logged;
- a finding with **no** verdict: stays unchallenged. If any remain, launch one more skeptic
  for just those. A finding still without a verdict after that **survives** (`refuted: false`,
  `skeptic: 'no verdict returned'`).

Save the state after each group, as today after each finding.

`prompts/skeptic.md`: "You get the findings of one review. Judge each on its own: try to
refute it from the code. Return one verdict per finding id. A finding survives only if you can
confirm the defect concretely; when unsure, it is refuted."

`maxTurns` for the skeptic: 40 stays.

### Record

After each group: `ledger.append({kind: 'verdict', stage, id, refuted, source})` per finding.
The PR's review summary already lists refuted findings; no change there.

## Tests

- `run_chain_test.dart`:
  - a spec review with two steps producing 3 and 0 findings: exactly one skeptic launch, whose
    brief contains all three ids and that step's diff;
  - a quality review with two batches of 2 findings each: two skeptic launches;
  - a skeptic that returns a verdict for only 2 of 3 ids: a second launch with the remaining
    id; if that returns nothing, the finding is confirmed, not dropped;
  - 10 findings from one reviewer with `skeptic_batch: 8`: two launches (8, then 2);
  - a halt between groups resumes at the next unchallenged group (state saved per group);
  - an old state file with no `source` still loads and challenges one finding per launch.
- `orchestrator_units_test.dart`: the skeptic schema requires `verdicts[].id`.
- Ledger: one `verdict` record per finding.

## Acceptance

- On the fake fixture with 6 findings from 2 reviewer runs, the fake runner records 2 skeptic
  launches (was 6).
- `just agentctl-test` clean.

## Do

- Keep the skeptic read-only and on Sonnet medium.
- Keep finding ids stable (`S1`, `Q3`): commits, PR comments and resume all key on them.
- Update step 4 of the review list in `workflow_chain_run.md`, the skeptic row in
  `workflow_roles_and_models.md`, and W16.

## Don't

- Don't merge the skeptic into the reviewer's own session: the point is a fresh context that
  did not write the finding.
- Don't run skeptics concurrently (the owner chose serial agents).
- Don't treat a missing verdict as refuted.
- Don't group findings from different reviewer runs to fill a batch: they are about different
  diffs.
