---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# ReviewState

One review stage's findings and progress, persisted as `review-<stage>.json`. Today in
`run_chain.dart`; freezed in `tool/agentctl/lib/src/chain/domain/entities/review_state.dart`.

## Facts

- Fields: `List<Finding> findings`, `bool posted`, `bool complete`, `List<String> reviewed`;
  getters `confirmed`, `deferred`.
- JSON hand-written, word for word: `toJson` keys `posted, complete, reviewed, findings`;
  `fromJson` reads missing `complete` as `true`, missing `posted` as `false`, missing
  `reviewed` as `[]` (A4). `@Freezed(fromJson: false, toJson: false)`.
- Today `ReviewState(findings, {posted = false, complete = false, reviewed})`; the freezed
  factory is all named, `findings` required.
- Read by `pr_body.dart` (`renderChainPr`'s `reviews`) and the wrap-up tallies; `pr_body.dart`
  imports it through `run_chain.dart`'s re-export until 06-04.
- Once frozen, a running review holds it in a [[specs/break_chain_runner/notes/review_book|ReviewBook]].

## Decisions

D4, D14
