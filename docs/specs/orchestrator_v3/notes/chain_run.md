---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# ChainRun

One chain run: `tool/agentctl/lib/src/orchestrator/run_chain.dart`, class `ChainRun`.

- Constructor takes `ws`, `topic`, `chainNumber`, `paths`, `github`, `runner`, `gates`, `sdk`, `log`, and injectable `sleep`, `now`, `resolveDependencies`, `historyPath`. This feature adds `board` (a [[specs/orchestrator_v3/notes/board|Board]], nullable: no config means no board writes).
- `run()` → `preflight()` (returns `false` → exit `ChainRun.restartCode` 75), then every goal's steps and `runGoal`, `runChainGate`, `runBench`, `runReview('spec')`, `runReview('quality')`, `wrapUp()`. A `Halt` (defined in `orchestrator/repo.dart`) goes to `reportHalt` and returns 1; a `GateError` escapes and becomes exit 2.
- `preflight()`: plan-check, branch/dirty checks, fetch, the previous-chain check, branch creation from `baseRef` (`origin/feat-<topic>`), rebase, start commit, push, the agentctl-changed restart, the chain PR and its labels.
- `wrapUp()` writes Progress into requirements.md, appends lessons, commits `docs(<topic>): chain NN wrap-up`, then `_finishOnGitHub()` (body, `agent:ready`, `markReady`, `refreshFeaturePr()`, history line).
- `_started` uses raw `DateTime.now()`; use the injected `now` for anything this feature measures.
- Tests: `tool/agentctl/test/run_chain_test.dart` — `chainFixture()` (real temp repo with a bare `origin`), `chainRun(f, paths, runner:, gates:, gh:)`, `FakeRunner`, `FakeGates`, `defaultAgent`, `chainCommits`. A second chain is added by writing `docs/specs/topic/chains/02-second/02-01-c.md` with `stepFile(...)`, committing and pushing. Shared GitHub fake: [[specs/orchestrator_v3/notes/fake_git_hub|FakeGitHub]].
