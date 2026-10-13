---
id: 01-03
title: "InfraRetry.runEither"
packages: [tool/agentctl]
tdd: strict
decisions: [D6]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/retry.dart
stubs: |
  // tool/agentctl/lib/src/orchestrator/retry.dart — class InfraRetry
  /// [op] again after a transient Left, with [run]'s delays, budget, display cap, log and record.
  Future<Either<Failure, T>> runEither<T>(String what, Future<Either<Failure, T>> Function() op) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/orchestrator/retry_either_test.dart
    cases:
      - "runEither returns a Right at once without sleeping"
      - "runEither retries a transient Left after 5s then 15s and returns the Right that follows (A2)"
      - "runEither returns a non-transient Left after one call"
      - "runEither returns Failure.infra naming what and the last message once the budget is spent (A2)"
      - "runEither records one retry row with attempts and seconds"
      - "runEither under InfraRetry.display stops after two attempts"
exemplar: tool/agentctl/test/repo_retry_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/retry_either_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): InfraRetry.runEither"
---
# 01-03 · InfraRetry.runEither

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/infra_retry|InfraRetry]] · [[specs/agentctl_repo/notes/infra_failure|InfraFailure]].

## Goal

Adapters that return `Either` retry an outage exactly as `InfraRetry.run` does today ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).

## Do

- Implement `runEither` on top of `retryInfra`: wrap `op` so a transient `Left` throws a private exception holding it, retry only that exception, unwrap it after; an `InfraFailure` from `retryInfra` becomes `Left(Failure.infra(what, <last failure's message>))`.
- A non-transient `Left` and any `Right` return from the first call.
- Same `sleep`, `now`, `budget`, `log`, `record` and `displayAttempts` as `run`; a retry row reads `{kind: retry, what, attempts, seconds}`.
- Tests use a fake `sleep`/`now` as `test/repo_retry_test.dart` does.

## Don't

- Don't change `run` or `retryInfra`.
- Don't add a `Clock` yet (07-06).
