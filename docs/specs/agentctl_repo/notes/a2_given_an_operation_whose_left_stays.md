---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A2
---
# A2 · Given an operation whose Left stays

Given an operation whose `Left` stays transient past the retry budget, when `InfraRetry.runEither` gives up, then it returns `Left(Failure.infra(what, last))`, and `orThrow()` throws an `InfraFailure` whose `what` and `lastError` are today's, so its message reads `<what>: still failing after retries: <last>`.
