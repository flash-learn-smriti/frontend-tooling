---
id: 05-04
title: "FindingFixer"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/review/finding_fixer.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/review/finding_fixer_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): FindingFixer out of the chain run"
---
# 05-04 · FindingFixer

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]] · [[specs/break_chain_runner/notes/review_book|ReviewBook]].

## Goal

`FindingFixer` holds `fixFinding`, `_defer`, `_discardAttempt` and `replyDeferred` (today `_replyDeferred`, which `runReview` calls until 05-05); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/review/finding_fixer.dart`: `class FindingFixer with RunAccess`, `@LazySingleton(scope: 'run')`, holding `fixFinding`, `_defer`, `_discardAttempt` and `replyDeferred` (today `_replyDeferred`, which `runReview` calls until 05-05) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `ladder`, `committer`, `reporter` (`ensureLabel`) and `lessons`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final fixer = FindingFixer(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `fixer.`.
- Move 'confirmed review findings are posted and fixed by one fixer run', 'a correctness finding in a test file asks for no new test' and group 'review remediation' to `test/chain/presentation/review/finding_fixer_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
