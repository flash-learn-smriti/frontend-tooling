---
id: 06-02
title: "GateRunner: status, protected paths, dependencies"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/gates/gate_runner_guards_test.dart
    cases:
      - "while a gate runs the status is gate with its key (A14)"
      - "after each gate run requireProtected is asked for the key, so a gate that changed run.sh halts before the next (A14)"
      - "stale dependencies are resolved for the key before the gate runs, so an SDK changed mid-run halts first (A14)"
      - "a pubspec with a git dependency throws the dependency halt before any gate runs (A14)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/gates/gate_runner_guards_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for GateRunner's guards"
---
# 06-02 · GateRunner: guards

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What GateRunner checks around each gate — status, protected paths, dependencies — is pinned
(A14).

## Do

- New file beside 06-01's, same construction.
- Status: inside `FakeGates.onRun`, read `StatusFile.load(u.paths.status, files: u.files)` and
  assert state `gate` and the key.
- Protected paths: `support.requireProtected` throws a `Halt` you build on the first call;
  `FakeGates.calls` holds one gate.
- Dependencies: leave `/w/.dart_tool/package_config.json` absent so they are stale; the
  `MockDependencies.resolve` stub throws a `Halt` (an SDK change) and `FakeGates.calls` is empty.
- Git dependency: seed `/w/packages/demo/pubspec.yaml` with a `git:` dependency and answer the
  `git show HEAD:packages/demo/pubspec.yaml` call on `u.shell` with the same file without it;
  `MockDependencies.dependencyHalt` returns the `Halt` that is thrown.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/run_support_test.dart` "the status file holds the gate being run" → case 1
- `test/e2e/run/run_support_test.dart` "protected paths a gate that modifies run.sh halts before the next gate" → case 2 (and 09-02)
- `test/e2e/run/dependencies_test.dart` "the SDK manifest an SDK changed mid-run halts before the next pub get" → case 3 (and 09-03)
- `test/e2e/run/dependencies_test.dart` "an agent that adds a git dependency halts before any gate" → case 4 (and 09-03)
