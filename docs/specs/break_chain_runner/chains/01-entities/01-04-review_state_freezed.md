---
id: 01-04
title: "ReviewState freezed with a ReviewBook"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D14, D20]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/review_state.dart
  - tool/agentctl/lib/src/chain/presentation/review/review_book.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/entities/review_state_test.dart test/chain/domain/entities/finding_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): ReviewState freezed"
---
# 01-04 · ReviewState freezed with a ReviewBook

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/review_state|ReviewState]] · [[specs/break_chain_runner/notes/review_book|ReviewBook]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

[[specs/break_chain_runner/notes/review_state|ReviewState]] is a freezed entity and a running review holds it in a [[specs/break_chain_runner/notes/review_book|ReviewBook]]; the files written are today's (A3, A4).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/domain/entities/review_state.dart`: the freezed `ReviewState` of the note, `confirmed`/`deferred` getters and hand-written JSON moved word for word; commit the generated freezed part. `addFindings` moves to the book.
- `chain/presentation/review/review_book.dart`: `ReviewBook` exactly as the note's API.
- `run_chain.dart`: delete `ReviewState` and `put`; add `export '../chain/domain/entities/review_state.dart';` (for `pr_body.dart`). `runReview` builds `ReviewBook(_reviewState(stage) ?? const ReviewState(findings: []))`; `conductReview`, `challengeFindings`, `postReview`, `fixFinding`, `_defer`, `_replyDeferred`, `_rule` take the book where they took `state`, and every `save(state)` is `save(book.state)`.
- Mutation sites: `state.posted = true` → `book.markPosted()`, the two `state.addFindings` → `book.addFindings`, the two `state.reviewed.add` → `book.markReviewed`, `state.complete = true` → `book.markComplete()`, `state.put` → `book.put`.
- `review_state_test.dart` imports `review_state.dart` and `finding.dart` instead of `run_chain.dart` and builds states with named arguments. `challengeFindings`'s `current(f)` (01-03) reads `book.state.findings`.

## Don't

- Don't save more or less often than today: `save` calls stay where they are.
- Don't change `toJson` or `fromJson`: 01-02's cases pass untouched.
- Don't read a finding after its `put` from the old variable.
