---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# LadderResult

What a ladder climb ended with.
`tool/agentctl/lib/src/chain/domain/entities/ladder_result.dart`, freezed.

## Facts

- Today `LadderResult(int rung, {AgentOutcome? dispute})`; the freezed factory is
  `LadderResult({required int rung, AgentOutcome? dispute})` with `bool get passed =>
  dispute == null` (needs `const LadderResult._();`).
- Built only by the ladder (`_passed` and the dispute return).

## Decisions

D14
