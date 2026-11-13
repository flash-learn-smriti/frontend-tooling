---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# Finding

A review finding with its skeptic, fix and defer state. Today a mutable class in
`run_chain.dart`; freezed in `tool/agentctl/lib/src/chain/domain/entities/finding.dart`.

## Facts

- Fields: `id`, `data` (`Map<String, Object?>`), `refuted`, `skeptic`, `challenged`,
  `source`, `deferred`, `deferReason`, `replied`. Getters `title`, `file`, `line`,
  `category`, `package`, `isCorrectness`, `inTest`, `inLib`, `removeTests` keep their code
  (needs `const Finding._();`).
- Today `Finding(id, data, {refuted = false, skeptic = '', challenged = false, source = '',
  deferred = false, deferReason = '', replied = false})`; the freezed factory has the same
  names, all named, `id` and `data` required, the same defaults.
- JSON stays hand-written, word for word: `toJson` keys `id, data, refuted, skeptic,
  challenged, source, deferred, defer_reason, replied`; `fromJson` reads a missing
  `challenged` as `true` (`!= false`), other missing booleans as `false`, missing strings as
  `''`. `@Freezed(fromJson: false, toJson: false)`, so freezed generates no JSON.
- Mutation sites today: `_rule` (`refuted`, `skeptic`, `challenged`), `_defer` (`deferred`,
  `deferReason`), `_replyDeferred` (`replied`).

## Decisions

D4, D14
