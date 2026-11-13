---
id: 02-04
title: "step-deps reports a plan defect"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/step_deps.dart
stubs: |
  // step_deps.dart — not a tdd-stub: stepDeps keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/step_deps_test.dart
    cases:
      - "a version-solving failure is not ok with the plan-defect summary and the conflict report, leaving the pubspec and HEAD (A7)"
      - "any other failing pub add leaves the pubspec as it was and keeps the could-not-be-applied summary (A7)"
      - "applies a human step's upgrade: and commits it with the deps trailers (A7)"
passes_at_red:
  - "any other failing pub add leaves the pubspec as it was and keeps the could-not-be-applied summary (A7)"
  - "applies a human step's upgrade: and commits it with the deps trailers (A7)"
exemplar: tool/agentctl/test/chain/presentation/step_deps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/step_deps_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): step-deps reports a plan defect"
---
# 02-04 · step-deps plan defect

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/plan_defect|plan defect]].

## Goal

A human step's unresolvable `deps:` reads as a plan defect in `just step-deps`, as it does in the deps phase (A7).

## Do

- `stepDeps`: when the applier's failure message is `unresolvable` (`gates/domain/solve_conflict.dart`), the summary is `plan defect: deps: of $id do not resolve with the workspace`; otherwise today's. `data: {'tail': failure.message}` in both.
- Tests: the existing case `a failing pub add leaves the pubspec as it was and is not ok` becomes the second case above, its reply's stderr `Could not find package nope at https://pub.dev`. The first case uses `extra01: 'deps: {upgrade: ["collection:^1.19.0"]}'` over a demo pubspec that lists `collection: ^1.18.0`, answers the add with `version solving failed`, and checks the summary, that `data['tail']` contains `version solving failed (a plan defect, not an outage)`, the pubspec bytes and HEAD.
- The third case answers the add with success and checks a new commit whose trailers include `Agent-Phase: deps`, as the file's existing version case does.

## Don't

- Don't throw a `Halt` or retry here: `step-deps` reports a `GateResult` as today.
- Don't change `deps()` or the already-applied check.
