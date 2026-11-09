---
id: 02-03
title: "The deps phase halts a plan defect and passes an outage on"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D9, D12]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/deps_phase.dart
stubs: |
  // deps_phase.dart — not a tdd-stub: run keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/deps_phase_test.dart
    cases:
      - "a version-solving failure halts at '01-01 deps' as a plan defect after one pub add, with no resolve and no commit (A6)"
      - "any other failing pub add keeps the could-not-be-applied halt (A6)"
      - "an exhausted pub outage propagates as an InfraFailure, not a deps halt (A6)"
      - "an upgrade-only step runs pub add, resolves and commits its deps (A6)"
passes_at_red:
  - "any other failing pub add keeps the could-not-be-applied halt (A6)"
  - "an upgrade-only step runs pub add, resolves and commits its deps (A6)"
exemplar: tool/agentctl/test/chain/presentation/phases/deps_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/phases/deps_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a deps solve failure halts as a plan defect"
---
# 02-03 · Plan-defect halt

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/deps_phase|DepsPhase]] · [[specs/agentctl_constraints/notes/plan_defect|plan defect]].

## Goal

The deps phase tells a plan defect from an outage: an unresolvable step halts with the plan-defect reason, an exhausted outage reaches the run as an infra failure (A6).

## Do

- `run`: add `on InfraFailure { rethrow; }` before `on GateError` (import `core/infra_failure.dart`).
- In the `GateError` handler, when `unresolvable(e.message)` (`gates/domain/solve_conflict.dart`) throw the plan-defect halt: same `where`, `details` and `step` as today, reason `plan defect: the step's deps: do not resolve with the workspace`. Otherwise today's halt, unchanged.
- Tests: replace the file's `late bool pubAddFails` with `late String? pubAddError` (null in `setUp`, meaning success); the `setUp` shell handler returns `ProcResult(1, '', pubAddError!)` for an `add` when it is set, since `RecordingShell` answers with the first matching reply and a later `on` never fires. Each failing case sets its own text. The existing case `a failing pub add throws a non-overridable Halt at '01-01 deps' carrying pub's output, with no resolve and no commit` becomes the second case above, `pubAddError` `Could not find package nope at https://pub.dev`, asserting that text in `details` and today's reason. The first case sets `version solving failed` and asserts the plan-defect reason, `overridable` false, `infra` false and exactly one `pub add` in `events`.
- The outage case builds the phase with `InfraRetry(clock: u.clock, budget: Duration.zero)` and every add answering `Could not resolve host: pub.dev`; it expects `throwsA(isA<InfraFailure>())`. The upgrade-only case uses `deps: {upgrade: ["equatable:^2.1.0"]}` over the file's `demo` pubspec and asserts `events` is `pub add equatable:^2.1.0`, `resolve`, `commit`.

## Don't

- Don't make the plan-defect halt overridable or infra, and open no issue (D12).
- Don't retry a solve failure: it is never transient (02-02).
