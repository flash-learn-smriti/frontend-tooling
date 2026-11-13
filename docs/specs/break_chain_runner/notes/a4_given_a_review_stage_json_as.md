---
tags:
  - spec-note
topic: break_chain_runner
kind: behaviour
id: A4
---
# A4 · Given a review-<stage>.json as today's code

Given a `review-<stage>.json` as today's code writes it, when it is read into a
`ReviewState` and written back, then the JSON string is identical (keys `posted, complete,
reviewed, findings`; each finding `id, data, refuted, skeptic, challenged, source,
deferred, defer_reason, replied`); a file without `challenged` or `complete` reads them as
`true`, without `reviewed` as `[]`, without `source` or `skeptic` as `''`, without
`refuted`, `deferred` or `replied` as `false`.
