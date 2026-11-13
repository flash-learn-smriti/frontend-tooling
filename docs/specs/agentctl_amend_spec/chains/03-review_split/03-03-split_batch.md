---
id: 03-03
title: "A quality batch whose reviewer overruns is reviewed again in halves"
packages: [tool/agentctl]
tdd: strict
decisions: [D29]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/review/review_pipeline.dart
stubs: |
  // lib/src/chain/presentation/review/review_pipeline.dart — not a tdd-stub:
  // `conductReview` keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_pipeline_conduct_test.dart
    cases:
      - "a quality batch whose reviewer overruns is reviewed again as B<n>a and B<n>b, each with its half's diff (A28)"
      - "the halves' findings carry their half as source, and B<n> is marked reviewed after both (A28)"
      - "a half whose reviewer overruns halts as today (A28)"
      - "a one-file batch whose reviewer overruns halts as today (A28)"
      - "a saved state with B2a reviewed, or with B2-split, launches only the halves still due for batch 2 (A28)"
passes_at_red:
  - "a one-file batch whose reviewer overruns halts as today (A28)"
exemplar: tool/agentctl/test/chain/presentation/review/skeptic_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/review/review_pipeline_conduct_test.dart test/chain/presentation/review/review_pipeline_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): split a review batch whose reviewer overruns"
---
# 03-03 · Split batch

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/review_split|review split]].

## Goal

A quality reviewer that runs out of tokens on a big batch no longer halts the chain: the batch is
reviewed again in two halves, once (A28).

## Do

- `review_pipeline.dart`, the quality branch of `conductReview`: when a half of batch `id` is
  already in `book.state.reviewed`, skip the whole-batch launch and review the halves. Otherwise a
  batch of two or more files launches with `overrunOk: true`, and a one-file batch as today.
- A whole-batch outcome with `structured == null` is an overrun: first `markReviewed('$id-split')`
  and `save`, so a resume goes straight to the halves rather than relaunching the whole batch on
  its nearly spent key. A batch with that marker, or with a reviewed half, skips the whole-batch
  launch. Each half `'$id' 'a'` and
  `'$id' 'b'` not yet reviewed launches with `runFixed(key: 'review/$stage/<half>')`, without
  `overrunOk`. Its brief says `half <a|b> of batch <i> of <n>` and holds that half's diff. Then
  `book.addFindings('Q', o, half)`, `markReviewed(half)` and `save`.
- `book.markReviewed(id)` and `save` follow the whole batch, or both halves.
- At red, the test-writer adds `overrunOk: any(named: 'overrunOk')` to the file's `runFixed`
  stub and to its `launched()` verify, so calls with `overrunOk: true` match.
- Tests extend the file's quality case: `diffs.qualityBatches` answers batches of three files and
  of one, and the `runFixed` stub answers `AgentOutcome(sessionId: 's', subtype:
  'budget_exceeded')` for the overrunning keys. A halt is the stub throwing the `Halt` that
  `runFixed` throws without `overrunOk`.

## Don't

- Don't split a spec review or a half: they halt as today (D29).
- Don't change the skeptic: it groups by source and reads a half's diff from step 03-02.
