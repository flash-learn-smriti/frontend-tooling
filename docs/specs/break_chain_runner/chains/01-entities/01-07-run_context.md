---
id: 01-07
title: "RunContext"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12, D20]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/run_context.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_codegen_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): RunContext"
---
# 01-07 · RunContext

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/run_context|RunContext]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`ChainRun`'s immutable inputs are one freezed [[specs/break_chain_runner/notes/run_context|RunContext]] (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/domain/entities/run_context.dart`: the freezed `RunContext` of the note, plus nullable `Future<void> Function()? resolveDependencies` and `Future<List<String>> Function()? checkSdk` (the constructor's hooks); `typedef Log` moved here. Commit the generated freezed part.
- `run_chain.dart`: the constructor keeps its parameter list and builds `final RunContext ctx` in its initializer list (`started: clock.now()`, `historyPath: historyPath ?? StatePaths.history()`).
- Delete the fields `ctx` now holds; `ChainRun` reads them through one-line getters (`String get topic => ctx.topic;` …, `started` for `_started`), and `tag`, `featBranch`, `branch` read `ctx`. The `late final resolveDependencies` / `checkSdk` keep their defaults over `ctx`'s hooks.
- `run_chain.dart` imports `run_context.dart` for `Log`; nothing else in `lib/` or `test/` names `Log`.

## Don't

- Don't change `ChainRun`'s constructor parameters or defaults; the harness and `entry.dart` stay as they are.
- Don't move mutable state into `RunContext` (01-08).
