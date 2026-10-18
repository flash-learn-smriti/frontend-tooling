---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# ReviewBook

The mutable holder of one stage's frozen [[specs/break_chain_runner/notes/review_state|ReviewState]] while a review runs.
`tool/agentctl/lib/src/chain/presentation/review/review_book.dart`.

## Facts

- API: `ReviewBook(ReviewState state)`, `ReviewState get state`, `Finding put(Finding f)`
  (replaces the finding with the same `id`, returns `f`), `void addFindings(String prefix,
  AgentOutcome o, String source)` (today's numbering, `'$prefix${n + 1}'`),
  `void markReviewed(String id)`, `void markComplete()`, `void markPosted()`.
- Code that held a `ReviewState state` holds a `ReviewBook book`; `save(state)` becomes
  `save(book.state)`, so the file written is today's.
- A finding read after its update is the copy `put` returned, never the stale one.

## Decisions

D14
