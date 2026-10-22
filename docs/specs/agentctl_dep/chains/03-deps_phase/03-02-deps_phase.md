---
id: 03-02
title: "The deps phase commits a step's declarations before red"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D19, D28, D31]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/deps_phase.dart
  - tool/agentctl/lib/src/orchestrator/trailers.dart
stubs: |
  // lib/src/chain/presentation/phases/deps_phase.dart
  @LazySingleton(as: Phase, scope: 'run')
  class DepsPhase with RunAccess implements Phase {
    DepsPhase({
      required this.ctx,
      required this.store,
      required this.ws,
      required this.committer,
      required this.dependencies,
      required this.infra,
    });
    @override
    final RunContext ctx;
    @override
    final RunStateStore store;
    final Workspace ws;
    final Committer committer;
    final Dependencies dependencies;
    final InfraRetry infra;
    @override
    int get order => 5;
    @override
    bool appliesTo(Step s) => throw UnimplementedError('tdd-stub');
    @override
    bool isDone(Step s) => throw UnimplementedError('tdd-stub');
    @override
    Future<void> run(Step s, {bool gateFirst = false}) =>
        throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/phases/deps_phase_test.dart
    cases:
      - "commits the step's deps and version as Agent-Phase deps before red (A1, A3)"
      - "resolves dependencies after applying them and before the commit (A1)"
      - "a step with neither key gets no deps commit (A4)"
      - "a failing pub add halts the step at deps with pub's output, no red and no override (A6)"
      - "a step whose deps commit exists runs no pub on a resumed run (A5)"
passes_at_red: ["a step with neither key gets no deps commit (A4)"]
exemplar: tool/agentctl/test/chain/presentation/phases/snap_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/deps_phase_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): a deps phase applies a step's declarations before red"
---
# 03-02 · DepsPhase

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/deps_phase|deps phase]] ·
[[specs/agentctl_dep/notes/deps_applier|DepsApplier]] · [[specs/agentctl_dep/notes/format_3|format 3]].

## Goal

Before any agent runs on a step, the orchestrator applies and commits its `deps:` and
`version:`, once (A1, A3–A6).

## Do

- `deps_phase.dart`: `DepsPhase` of the stubs, `appliesTo`, `isDone` and `run` exactly as the
  deps phase note says (`InfraRetry` around the applier, the `Halt` text, `dependencies.resolve`,
  then `committer.commitPhase` with subject, trailers and scope as written there).
- `trailers.dart`: add `'deps'` to `phases` and name it in the doc comment.
- Regenerate and commit `lib/src/core/di/injection.config.dart` (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Test-writer: in `phase_registration_test.dart` (:68-92) the expectations become six phases,
  orders `[5, 10, 20, 30, 40, 50]`, `DepsPhase` first, and the case "the run scope holds five
  phases, one of each kind (A5)" is renamed "the run scope holds six phases, one of each kind (A5)";
  nothing else there changes. The test-writer runs `gen.dart` at red so `DepsPhase` is registered.
- Tests on `chainFixture()`, run with `chainRun(…, ws: Workspace(f.dir.path, shell), resolveDependencies: …)`.
  `shell` is a `RecordingShell(passThrough: (exe, args) => !(args.isNotEmpty && args.first == 'pub'))`.
  plan.md is format 3 with `| demo | 0.1.0 | 0.2.0 | 01-01 |`; `demo`'s committed pubspec gains
  `dependencies:\n  equatable: ^2.0.0\n`. 01-01 gets
  `version: 0.2.0\ndeps: {add: ["collection:^1.19.0"], remove: [equatable]}\n`; push before running.
- The main case answers `pub add` with a `shell.onCall` that also writes the root `pubspec.lock`.
  Expectations: 01-01's commit phases are `['deps', 'red', 'green', 'polish', 'done']`, and the deps
  commit changes exactly `packages/demo/pubspec.yaml` and `pubspec.lock`. The resolve callback runs after the pub calls and
  before the deps commit exists. With `pub add` answered exit 1 the run returns 1 with
  `labels [agent:halted]` (as `snap_phase_test.dart` asserts a halt), has no red commit, and its halt
  record (`paths.halt('01')`) has `overridable: false`. The
  resume case commits and pushes an empty `build: 01-01 deps and version` with the four trailers
  first: no `pub` call is recorded. The neither-key case keeps the fixture's format-2 plan and
  steps unchanged (a format-3 plan would require `version:` on 01-01).

## Don't

- Don't change `nextUnit`; 03-03 does.
- Don't touch `pr_body.dart`, `github_reporter.dart` or `gate_override.dart` (D28).
- Don't change `check_gate.dart` or `step_context.dart`; 03-04 does.
