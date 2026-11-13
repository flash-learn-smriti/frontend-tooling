---
id: 05-02
title: "ReviewDiffs and Skeptic"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/review/review_diffs.dart
  - tool/agentctl/lib/src/chain/presentation/review/skeptic.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/review/skeptic_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): ReviewDiffs and Skeptic out of the chain run"
---
# 05-02 · ReviewDiffs and Skeptic

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]] · [[specs/break_chain_runner/notes/review_book|ReviewBook]].

## Goal

`ReviewDiffs` holds the review diff helpers and `Skeptic` the skeptic pass; `ChainRun` builds and calls them (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `review_diffs.dart`: `class ReviewDiffs with RunAccess` holding `qualityBatches`, `diffOf`, `inlineDiff`, `unitDiff` with `_batchLimit`, `_inlineLimit` and `_notReviewed` (today `_qualityBatches`, `_diffOf`, `_inlineDiff`, `_unitDiff`), taking `committer`. `skeptic.dart`: `class Skeptic with RunAccess` holding `challengeFindings`, `_rule`, `_skepticBrief`, taking `agents`, `diffs` and `committer` (`chainBase`). Both `@LazySingleton(scope: 'run')`; commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; `late final diffs = ReviewDiffs(…)`, `late final skeptic = Skeptic(…)`; callers use `diffs.` and `skeptic.`.
- Move group 'one skeptic per reviewer run' to `test/chain/presentation/review/skeptic_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
