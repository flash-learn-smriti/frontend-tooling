---
id: 05-03
title: "PlanChecker: plan-check of the spec on disk, in-process"
packages: [tool/agentctl]
tdd: strict
decisions: [D17]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/plan_checker.dart
stubs: |
  // lib/src/chain/presentation/run/plan_checker.dart
  /// Steps already run: every step of a chain below [chainNumber], and every
  /// non-empty step id of [commits].
  Set<String> doneSteps(
    Plan plan,
    int chainNumber,
    Iterable<TrailerCommit> commits,
  ) => throw UnimplementedError('tdd-stub');

  @LazySingleton(scope: 'run')
  class PlanChecker with RunAccess {
    PlanChecker({
      required this.ctx,
      required this.store,
      required this.ws,
      required this.configFiles,
    });
    @override
    final RunContext ctx;
    @override
    final RunStateStore store;
    final Workspace ws;
    final ConfigFiles configFiles;
    /// plan-check of the spec as it is on disk now.
    Future<List<String>> issues() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/run/plan_checker_test.dart
    cases:
      - "doneSteps holds every step of a lower chain and every step with a commit (A11)"
      - "doneSteps leaves out unrun steps of this chain and of later chains (A11)"
      - "a plan without problems on disk has no issue (A11)"
      - "a step file without ## Do gives its step issue (A11)"
exemplar: tool/agentctl/test/chain/presentation/phases/step_pipeline_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/run/plan_checker_test.dart"
forbid: ['\bprint\(', 'GateCall']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): plan-check the spec on disk in-process"
---
# 05-03 · PlanChecker

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/plan_checker|PlanChecker]].

## Goal

An amendment can be plan-checked the way preflight checks the plan, without a gate process
(A11).

## Do

- `lib/src/chain/presentation/run/plan_checker.dart`, a new file: `doneSteps` and `PlanChecker`
  of the stubs, as the PlanChecker note defines them.
- Regenerate and commit the DI config (`dart run tool/agentctl/bin/gen.dart tool/agentctl` from
  the repo root).
- `doneSteps` cases use `planOf`/`planStep` (`test/support/plan_builders.dart`) over chains 1, 2
  and 3, with `chainNumber` 2, and `TrailerCommit` literals: one for 02-01 and one with an empty
  `Step`.
- `issues()` cases run on `RunUnit()`, with the spec on the in-memory disk: `/w/docs/specs/topic/plan.md` is `plan2` and `/w/docs/specs/topic/requirements.md` is `'# r\n'` (`test/_fixture.dart`), and every step is written with `u.seed`. `/w/tool/agentctl/config.yaml` is
  `File('config.yaml').readAsStringSync()`. `configFiles` is a local fake whose `at` returns
  `ConfigRepository(path, files: u.files)`.
- The `## Do` case writes 01-02 with `stepFile2(id: '01-02', body: '## Goal\n\nG.\n')` and
  expects an issue containing `body has no "## Do" section`.

## Don't

- Don't run the `plan-check` gate as a process: a gate run over the uncommitted spec would halt on
  the protected path.
- Don't change `preflight.dart`: its own done set stays as it is.
