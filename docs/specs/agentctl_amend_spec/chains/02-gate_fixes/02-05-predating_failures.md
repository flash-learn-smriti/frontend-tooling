---
id: 02-05
title: "Which failing tests already failed at the chain base"
packages: [tool/agentctl]
tdd: strict
decisions: [D27]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/base_failures.dart
stubs: |
  // lib/src/gates/domain/base_failures.dart
  /// The failing tests of [now] that fail at the chain base too, by package
  /// dir: the same name, in the same file below the package dir. A package
  /// with no run in [atBase], or whose run there did not compile, has none.
  Map<String, List<TestOutcome>> predatingFailures(
    Map<String, TestRun> now,
    Map<String, TestRun> atBase,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/domain/base_failures_test.dart
    cases:
      - "a test failing now and at base by name and file predates the chain (A26)"
      - "a test that passes at base does not predate the chain (A26)"
      - "a test of the same name in another file does not predate the chain (A26)"
      - "files compare below the package dir, whatever the worktree's root (A26)"
      - "a package whose base run did not compile, or that has none, has no predating test (A26)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/gates/domain/base_failures_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): tell which failures predate the chain"
---
# 02-05 · Predating failures

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/base_failures|base failures]].

## Goal

The chain gate can tell a failure the chain caused from one it inherited, by the test's own
outcome at the chain base (A26).

## Do

- `lib/src/gates/domain/base_failures.dart`, a new file: `predatingFailures` of the stubs. For
  each package `dir` of `now`, a failing outcome `t` (`TestRun.failing`) predates when the base
  run compiled and one of its failing outcomes has `t.name` and the same file below the package:
  the part of `file` after the last `/$dir/`, or all of it when `/$dir/` is absent.
- A package with no predating test is left out of the result.
- Tests build `TestRun(exitCode, tests, loadErrors, '')` and `TestOutcome(name, file)` with
  `result` set, from `package:agentctl/src/flutter_tests.dart`. The root case puts the same test at
  `/w/packages/demo/test/a_test.dart` and `/state/gate-cache/base-02/packages/demo/test/a_test.dart`.

## Don't

- Don't run anything: step 02-06 runs the base, step 02-07 wires both into the gate.
- Don't count a load error as a predating failure: a suite that doesn't compile now is the
  chain's.
