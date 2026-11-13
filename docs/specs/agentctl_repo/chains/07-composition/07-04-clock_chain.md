---
id: 07-04
title: "ChainRun on Clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D13]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/trusted_root_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(']
commit: "refactor(agentctl): ChainRun on Clock"
---
# 07-04 · ChainRun on Clock

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/clock|Clock]] · [[specs/agentctl_repo/notes/fake_clock|FakeClock]] · [[specs/agentctl_repo/notes/function_clock|FunctionClock]] · [[specs/agentctl_repo/notes/chain_run|ChainRun]] · [[specs/agentctl_repo/notes/test_support|test support]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The chain run reads time and sleeps through [[specs/agentctl_repo/notes/clock|Clock]].

## Do

- `ChainRun` takes `Clock clock` instead of `sleep` and `now`; every `DateTime.now()`, `now()` and `sleep(...)` in `run_chain.dart` uses it; its own `InfraRetry` (until 07-05) and default `StatusFile` get `clock.sleep`/`clock.now`.
- `entry.dart` passes `getIt<Clock>()`.
- Add `test/support/function_clock.dart`: `FunctionClock(DateTime Function() now, Future<void> Function(Duration) sleep) implements Clock`. The test helpers keep their `now:`/`sleep:` parameters and build a `FunctionClock` from them, so each test keeps its exact time semantics (setup only).

## Don't

- Don't change a timestamp format or a sleep length.
- Don't swap a test's `now`/`sleep` functions for a `FakeClock`: its semantics differ.
