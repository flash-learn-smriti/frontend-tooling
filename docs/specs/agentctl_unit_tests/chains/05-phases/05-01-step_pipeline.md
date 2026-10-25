---
id: 05-01
title: "StepPipeline and the phase registration"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.4
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/step_pipeline_test.dart
    cases:
      - "phases given out of order run once each in ascending order, each with gateFirst false (A13)"
      - "a phase whose appliesTo is false or whose isDone is true is not run (A13)"
      - "when the step's last commit is a human one, only the first phase run gets gateFirst true (A13)"
      - "a step with a done commit in the chain runs no phase (A13)"
  - file: tool/agentctl/test/chain/presentation/phases/phase_registration_test.dart
    cases:
      - "the run scope holds six phases, one of each kind (A5)"
      - "the step pipeline of the run scope holds the phases in that order (A5)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/step_pipeline_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the step pipeline and the phase registration"
---
# 05-01 · StepPipeline and the registration

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

Which phases run, in what order and with what `gateFirst`, is pinned on StepPipeline over mock
phases; the run scope's six phases are pinned without a fixture (A13).

## Do

- `step_pipeline_test.dart`: StepPipeline (`lib/src/chain/presentation/phases/step_pipeline.dart`,
  constructor :10) from a `RunUnit`'s `ctx`, `store` and a list of `MockPhase` (`implements
  Phase`, add to `mocks.dart`) with orders 30, 10, 20; record the order of `run` calls and their
  `gateFirst:`. Commits come from `u.commit(…)` (a `human` phase commit for case 3, `done` for 4).
- `phase_registration_test.dart`: the scope the end-to-end file built with `chainFixture`, built
  from a `RunUnit` instead: `configureDependencies(GetIt.asNewInstance())`, `pushRunScope(…, ws:
  u.ws, retry: () => InfraRetry(clock: u.clock), paths: u.paths, ledger: u.ledger)`, then
  `pushChainRunScope(…, ctx: u.ctx, initial: u.store.value, git: MockGitRepositoryInterface(),
  github: FakeGitHub(), repo: Repo(u.ws, git: <that mock>), runner: FakeRunner(…), gates:
  FakeGates(), launcher: RunShLauncher(u.shell, u.paths), status: u.status, clock: u.clock)`.
  The two cases keep the end-to-end file's names and expectations (`getAll<Phase>()`: six
  phases, orders `[5, 10, 20, 30, 40, 50]`; the pipeline holds them in that order).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/phases/phase_registration_test.dart` "the run scope holds six phases, one of each kind (A5)" → the case of the same name
- `test/e2e/phases/phase_registration_test.dart` "the step pipeline of the run scope holds the phases in that order (A5)" → the case of the same name
- `test/e2e/phases/phase_registration_test.dart` "a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5)" → case 1 (and 05-05)
- `test/e2e/phases/phase_registration_test.dart` "a strict step without goldens runs no snap gate (A5)" → case 2 (and 05-05)
- `test/e2e/phases/step_pipeline_test.dart` "a refactor step a refactor step skips red and runs green, polish and check (A24)" → case 2 (and 05-03)
- `test/e2e/phases/step_pipeline_test.dart` "a refactor step (guard) a strict step still runs red first (A28)" → case 1 (and 05-03)
- `test/e2e/phases/green_phase_test.dart` "a human fix after a halt re-runs that phase gate first" → case 3 (and 04-03)
- `test/e2e/phases/red_phase_test.dart` "a characterize step a resumed characterize step after red does not launch the implementer (A47)" → cases 2, 3 (and 05-03, 05-04)
