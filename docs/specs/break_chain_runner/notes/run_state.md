---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# RunState

The run's mutable state as one freezed value, held by [[specs/break_chain_runner/notes/run_state_store|RunStateStore]].
`tool/agentctl/lib/src/chain/domain/entities/run_state.dart`.

## Facts

- Fields, from `ChainRun` today: `Plan? plan` and `Chain? chain` (today `late final`, set in
  preflight), `String baseRef`, `String prBase` (today `late` defaults `'origin/$featBranch'`
  and `featBranch`, so `ChainRun` passes them when it builds the store),
  `List<TrailerCommit> commits`, `PullRequest? pr`, `Issue? chainIssue`, `String stackLine`,
  `int? featureIssue`, `String lessonsAdded`, `GateOverride? pendingOverride` (`_override`),
  `String? overrideReason`, `AgentOutcome? lastAgent`, `String? retryUnit`,
  `bool retryExhausted`, `bool haltStale`, `String currentKey` (`_key`),
  `bool interruptRecorded`.
- Defaults match today's initial values (`commits: []`, strings `''`, flags `false`).
- `plan` read before preflight sets it now fails a null check instead of a
  `LateInitializationError`; nothing does, so only a crash text could differ.
- `@freezed`, no JSON: nothing persists it.

## Decisions

D13
