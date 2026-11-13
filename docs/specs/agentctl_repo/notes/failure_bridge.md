---
tags:
  - spec-note
topic: agentctl_repo
kind: term
---
# Failure bridge

How an `Either` from a new interface turns back into today's exception, so every halt text,
gate JSON `error` and exit code stays byte for byte the same while the callers are legacy code.

Where it lives: `Failure.gate`, `Failure.infra` in `tool/agentctl/lib/src/core/failure.dart`;
`orThrow()` in `tool/agentctl/lib/src/core/failure_bridge.dart`; `InfraRetry.runEither` in
`tool/agentctl/lib/src/orchestrator/retry.dart`.

## Facts

- `Failure.gate(String text, {@Default(false) bool isTransient})` (case class `GateFailure`): the
  exact text a `GateError` carried before, e.g. `git rev-parse HEAD failed: <stderr>`,
  `gh pr list --head failed: <output>`, `push to <branch> rejected: <output>`. `message` returns
  `text` unchanged; `transient` returns `isTransient`. The fields can't be named `message` or
  `transient`: those are the base class's getters.
- `Failure.infra(String what, String lastError)` (case class `RetriesExhausted`): retries ran out. `message` is
  `<what>: still failing after retries: <lastError>` (today's `InfraFailure` text); `transient` is
  false (a spent budget is never retried again).
- `extension FailureOrThrow<T> on Either<Failure, T> { T orThrow(); }`: `Right(v)` gives `v`;
  `Left(Failure.gate)` throws `GateError(text, transient: isTransient)`;
  `Left(Failure.infra)` throws `InfraFailure(what, lastError)`; any other `Left` throws
  `GateError(failure.message, transient: failure.transient)`.
- `extension FutureFailureOrThrow<T> on Future<Either<Failure, T>> { Future<T> orThrow(); }`, so
  a call site reads `await git.head().orThrow()`.
- `Failure fromThrown(Object error)` (same file): a `GateError` that is not an `InfraFailure`
  becomes `Failure.gate(e.message, isTransient: e.transient)`; an `InfraFailure` becomes
  `Failure.infra(e.what, '${e.lastError}')`; anything else is rethrown. Test fakes use it to
  script a failure (see the [[specs/agentctl_repo/notes/additive_migration|additive migration]]).
- `LegacyOrThrow<T> on Future<T>` (in the same `failure_bridge.dart`, 04-03 to 07-09) is a
  passthrough `orThrow()` on a plain future, so a call site can be folded before its interface
  flips. Dart picks `FutureFailureOrThrow` for a `Future<Either<Failure, T>>`: its on-type is more
  specific (checked while planning).
- `InfraRetry.runEither<T>(String what, Future<Either<Failure, T>> Function() op)` retries a
  transient `Left` with today's delays, budget, display cap, log and `retry` ledger record, and
  returns `Left(Failure.infra(what, last.message))` when they run out; a non-transient `Left`
  returns at once, a `Right` at once.
- `core/` may import the legacy `result.dart` and `orchestrator/retry.dart` for `GateError` and
  `InfraFailure`; it may not import an area.

## Decisions

D4, D5, D6, D20.
