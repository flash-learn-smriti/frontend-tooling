---
id: 02-07
title: "The chain gate leaves out failures that predate the chain"
packages: [tool/agentctl]
tdd: strict
decisions: [D27]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/workspace_gate.dart
  - tool/agentctl/lib/src/gates/presentation/commands/chain_gate_command.dart
stubs: |
  // lib/src/gates/presentation/workspace_gate.dart — not a tdd-stub:
  // workspaceGate gains an optional named
  // `Future<Map<String, TestRun>> Function(Map<String, List<String>>)? atBase`.
tests:
  - file: tool/agentctl/test/workspace_gate_test.dart
    cases:
      - "a failing test that also fails at base is under failing_at_base and the test check passes (A26)"
      - "a failing test that passes at base still fails the test check (A26)"
      - "atBase is asked only for the failing packages' failing test files (A26)"
      - "a package that failed to compile at HEAD fails as today (A26)"
      - "without atBase nothing runs at base (A26)"
passes_at_red:
  - "a package that failed to compile at HEAD fails as today (A26)"
  - "without atBase nothing runs at base (A26)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_changes_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/workspace_gate_test.dart test/gates/presentation/commands/chain_gate_command_test.dart"
forbid: ['\bprint\(']
commit: "fix(agentctl): the chain gate leaves out failures it inherited"
---
# 02-07 · Base failures in the chain gate

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/base_failures|base failures]].

## Goal

A test already red at the chain base, such as a lessons file over its cap after the previous
chain's wrap-up, no longer fails this chain's gate and sends fixers after it. It is still
reported (A26).

## Do

- `workspace_gate.dart`: after every package (and the agentctl suite) has run, when `failing` is
  not empty and `atBase` is given, call it with each failing package's failing test files,
  package-relative, from its compiled run. With `predatingFailures(failing, baseRuns)`, drop those
  outcomes; a package left with no failing outcome and no load error leaves `failing`.
- `data` gains `failing_at_base: {dir: [names]}` when any predate; `checks['test']` and
  `failing_packages` follow the remaining `failing`.
- When nothing fails after the subtraction, the agentctl suite's lcov is read as for a pass, so
  `agentctl_coverage` is still reported.
- `chain_gate_command.dart`: with `AGENT_CACHE_DIR` set, pass `atBase: (files) =>
  GetIt.instance<BaseTests>().runAtBase(ws, base, p.join(cacheDir, 'base-<chain>'), files)`, as
  it resolves `GitRepositoryInterface`; without it, none. It imports only the domain interface.
- Tests run `workspaceGate` as the test file does, its shell failing the chosen test, and pass a
  fake `atBase` that records its argument and answers a `TestRun` built by hand.

## Don't

- Don't run at base when nothing fails: the base run costs an extract and a test run.
- Don't cache anything about base runs.
