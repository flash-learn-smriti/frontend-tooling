---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# Chain run harness

The shared test harness for chain runs. `tool/agentctl/test/support/chain_run_harness.dart`,
moved from the top of `run_chain_test.dart` in 01-01.

## Facts

- Holds `FakeGates`, `CheckGates`, `result`, `findingIds`, `verdicts`, `finding`,
  `chainFixture`, `chainParts`, `chainRun`, `defaultAgent`, `stackedFixture`, `chainCommits`.
- `chainRun(f, paths, {…})` returns a `ChainRun` built with fakes. From 07-03
  `chainRunScope(f, paths, {…})` builds a `GetIt.asNewInstance()`, calls
  `configureDependencies`, `pushRunScope` and `pushChainRunScope` with the fakes and returns
  the `GetIt`; `chainRun` returns `chainRunScope(…)<ChainRun>()`, keeping its parameter
  list; it gains named overrides for what the direct `ChainRun(` builds pass today (a
  `FileStore` for the workspace, a `Clock`, a `Shell`, `ledger`/`infra`/`repo` from
  `chainParts`).
- `chainFixture` reads templates and prompts from `Directory.current` (the agentctl dir).

## Decisions

D7, D16
