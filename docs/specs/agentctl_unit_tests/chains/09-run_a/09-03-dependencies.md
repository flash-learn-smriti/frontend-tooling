---
id: 09-03
title: "Dependencies"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/dependencies_test.dart
    cases:
      - "resolve with an SDK change throws a Halt at where whose details list the changed file and say --force, and never resolves (A17)"
      - "resolve with an unchanged SDK resolves once (A17)"
      - "dependencyHalt says a pubspec declares a dependency source agents may not add, one line per problem (A17)"
      - "pubGet retries a flutter pub get that printed 'Network is unreachable' and returns after the second, successful run (A17)"
      - "pubGet with a git dependency in packages/demo throws the dependency halt and runs no flutter pub get (A17)"
      - "pubGet whose flutter pub get fails without a network error throws a non-transient GateError 'flutter pub get failed:' with the output's tail (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/dependencies_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Dependencies"
---
# 09-03 · Dependencies

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The SDK check, the dependency halt and pub get's retry are pinned on Dependencies (A17).

## Do

- `dependencies_test.dart`: Dependencies (`lib/src/chain/presentation/run/dependencies.dart`,
  constructor :16) from a `RunUnit` built with `checkSdk`/`resolveDependencies` closures the case
  needs (never null: the default reads the real disk); `infra` a real `InfraRetry(clock: u.clock)`.
- `sdkChangedDetails` reads files outside the store and names a home-based path: assert only
  `contains('- bin/flutter')` and `contains('--force')`.
- `pubGet` calls the top-level `deps()` through `u.shell` (`RecordingShell.onEach` for the two
  answers); seed `/w/.dart_tool/hooks_runner/shared/download-x/` as a directory entry and no
  root `pubspec.yaml`; the git dependency is in `/w/packages/demo/pubspec.yaml`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/dependencies_test.dart` unless named:

- "the SDK manifest a changed SDK stops preflight before pub get runs" → case 1 (and 11-04)
- "the SDK manifest an SDK changed mid-run halts before the next pub get" → cases 1, 2 (and 06-02)
- "an agent that adds a git dependency halts before any gate" → cases 3, 5 (and 06-02; `test/deps_test.dart` pubspecProblems)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures flutter pub get is retried when pub.dev is unreachable" → case 4
