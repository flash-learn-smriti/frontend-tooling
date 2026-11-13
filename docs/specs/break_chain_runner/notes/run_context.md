---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# RunContext

The run's immutable inputs, one freezed value per run.
`tool/agentctl/lib/src/chain/domain/entities/run_context.dart`.

## Facts

- Fields (from `ChainRun`'s constructor today): `String topic`, `int chainNumber`,
  `bool selfHosting`, `Budgets budgets`, `LadderConfig ladderConfig`, `String sdk`,
  `bool retry`, `String historyPath`, `GateOverride? gateOverride`, `TrustedRoot? root`,
  `Board? board`, `Supervisor? supervisor`, `Log log`, `DateTime started` (today's
  `_started`, read from the clock when the run is built), and the constructor's test hooks
  `Future<void> Function()? resolveDependencies` and `Future<List<String>> Function()?
  checkSdk` (null: the defaults).
- Getters: `tag` (`chainNumber` padded to two digits), `featBranch` (`featureBranch(topic)`),
  `branch` (`chainBranch(topic, tag)`); needs `const RunContext._();`.
- The nullable adapters live here because GetIt cannot register a null.
- `typedef Log = void Function(String line);` moves here from `run_chain.dart`.
- `@freezed`, no JSON. The plain classes it holds are not changed.

## Decisions

D12
