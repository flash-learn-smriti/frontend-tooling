---
tags:
  - spec
topic: agentctl_unit_tests
format: 3
---
# Agentctl unit tests — plan

Requirement: [[specs/agentctl_unit_tests/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (its feature `agentctl_test_pyramid`). Builds on
[[specs/agentctl_dep/plan|agentctl_dep]] (format 3, the deps phase, `step-deps`).

Chain 01 adds the [[specs/agentctl_unit_tests/notes/line_coverage|line coverage]] report and the
[[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]] to the chain gate. Chain 02
(a [[specs/agentctl_unit_tests/notes/human_chain|human chain]]) moves the chain-run tests to the
[[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]] `test/e2e/`, freeing their paths.
Chains 03–11 pin every collaborator with solitary unit tests on the
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]], each step naming the end-to-end
cases it replaces ([[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]]).
Chain 12 adds the command tests and the five smoke flows. Chain 13 (human) deletes the old files,
adds the layer budget test and updates the docs. Every agent step runs the trusted root, which
has no floor check yet, so the human compares coverage on each chain PR (A11).

## Decisions

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Flag | `self_hosting: true` added to requirements.md while planning; `publish-plan` commits it. (user) |
| D2 | Unit mode | The unit tests are `tdd: characterize`, not `strict` as the requirement said: the code exists, so a case cannot fail on a stub. Each step changes no `lib/` file; a failing case is a finding and halts. *(planner; the user did not object)* |
| D3 | Deletions | The end-to-end files are deleted whole in the final human chain 13, one `tdd: none` step per area, each with a table of every deleted case and its replacement. An agent `tdd: none` step can only delete whole test files and must list a `lib/` file. (user) |
| D4 | Move | Human chain 02 moves the 26 chain-run files of `test/chain/presentation/**` to the same path under `test/e2e/` with names unchanged, so the unit tests can take the mirrored paths. `run/deps_applier_test.dart`, `step_deps_test.dart` and `gate_argv_test.dart` stay. (user) |
| D5 | Commands | Only commands with logic reachable without a lib change get unit tests: run-chain's argument checks, chain-gate's `--base`, progress's chain number, publish-milestone without a board config, dev-env, estimates (A18). `status`, `restack`, `feature-run`, `feature-start`, `feature-finish`, `rollback` and the gate commands' report names need a lib change and stay out. *(user; the list: planner)* |
| D6 | Floor source | `feature-start --self-hosting` measures `tool/agentctl`'s line coverage after `pub get` and codegen and writes `coverage_floor:` into the new requirements.md, committed and pushed (A10). This feature's floor, 88.7, was measured while planning. (user) |
| D7 | Slack | The gate fails only below floor − 0.5, compared in tenths. (user) |
| D8 | Smoke | Five flows, one file and one case each, under `test/e2e/`: happy path, halt and resume, review fix, test dispute, self-hosted step (A19–A23). (user) |
| D9 | Target | "Under 60 s" is `dart test` alone in `tool/agentctl` on the 12-core dev machine, without coverage, measured by hand in 13-05 (A26). The budget code holds is the count in `test/test_layers_test.dart` (A24). (user) |
| D10 | Scale | 67 steps in 13 chains, one feature. (user) |
| D11 | Coverage tool | `dart test --reporter json --coverage-path=coverage/lcov.info`, built into `package:test`, so no new dependency; hand-written `lib/` lines only; percent rounded down to one decimal. *(planner)* |
| D12 | Floor key | `coverage_floor: <number>` in requirements.md frontmatter, read by `frontmatterNumber(doc, key)`, moved from `estimates.dart` beside `frontmatterFlag` and tightened. *(planner)* |
| D13 | Floor read | `ChainGateCommand` reads the floor from the worktree's `docs/specs/<topic>/requirements.md` and passes it to `workspaceGate(…, coverageFloor:)`; agents cannot write `docs/`. *(planner)* |
| D14 | Report | The coverage goes into the chain gate's summary (so the PR's Gates line shows it) and its data key `agentctl_coverage`; `pr_body.dart` and the PR template do not change. *(planner)* |
| D15 | Unit style | Solitary: the class under test is built directly, its collaborators are mocktail mocks of the concrete classes in `test/support/mocks.dart`, the I/O edges are the existing fakes and `MemoryFileStore`; shared setup in `test/support/run_unit.dart`. *(planner)* |
| D16 | No fixtures | Unit steps carry `forbid_tests` against `chainFixture(`, `chainRun(`, `Fixture.create(`, `IoShell(`, `Directory.systemTemp` and `Process.` (except the smoke steps). *(planner)* |
| D17 | Trust rule | Inside this feature the floor is not enforced: the human runs `just agentctl-coverage` on each chain PR and compares with 88.2 (A11). *(planner, from the requirement)* |
| D18 | Versions | `tool/agentctl` takes a minor in chain 01 (a new command and gate check) and a patch in every later chain. *(planner)* |
| D19 | Out of scope | The chain runs in `trusted_root_test.dart` and `agentctl_codegen_test.dart` (allowed by A24), the slow flat files, the app's tests. *(planner)* |
| D20 | Pure-Dart lcov | `runPackageTests(…, coverage: true)` on a package without the Flutter SDK passes `--coverage-path=coverage/lcov.info`, so the chain gate's diff coverage counts pure-Dart packages under `packages/` too, and the `ponytail:` in `flutter_tests.dart` goes (A3). *(planner)* |
| D21 | Test files | Unit tests mirror `lib/src/` under `test/`. A class needing more than one step gets one file per step beside it: `<class>_<aspect>_test.dart`. Characterize steps may list several test files (6 cases in all), used to pack small classes. *(planner)* |
| D22 | Replacements | An existing test that already pins a behaviour counts as its replacement and is named in the deletion table; nothing new is written for it. *(planner)* |
| D23 | Command | `agentctl coverage <package-dir>` is a `GateCommand` over `measureCoverage` in `gates/domain/coverage.dart`, so `feature-start` (area `feature`) may import it. *(planner)* |
| D24 | Gate time | The chain gate's agentctl suite always runs with coverage, about 35 % slower than without, until the suite is fast. *(planner)* |
| D25 | Fixer brief | The chain gate fixer's task text gains a sentence for `agentctl_coverage` (06-04), after the ChainGate unit harness exists. *(planner)* |
| D26 | Smoke harness | The smoke files use `chain_run_harness.dart` as the moved files do; it stays after chain 13, which deletes only helpers no test uses any more. *(planner)* |
| D27 | Properties | No `fuzzProperty` cases: `fuzz_support` depends on Flutter and `tool/agentctl` is pure Dart. The new parsing in 01-01 and 01-03 is pinned by example cases, edge values included. *(planner)* |

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.80.0 | 0.81.0 | 01-01 |
| tool/agentctl | 0.81.0 | 0.81.1 | 02-01 |
| tool/agentctl | 0.81.1 | 0.81.2 | 03-01 |
| tool/agentctl | 0.81.2 | 0.81.3 | 04-01 |
| tool/agentctl | 0.81.3 | 0.81.4 | 05-01 |
| tool/agentctl | 0.81.4 | 0.81.5 | 06-01 |
| tool/agentctl | 0.81.5 | 0.81.6 | 07-01 |
| tool/agentctl | 0.81.6 | 0.81.7 | 08-01 |
| tool/agentctl | 0.81.7 | 0.81.8 | 09-01 |
| tool/agentctl | 0.81.8 | 0.81.9 | 10-01 |
| tool/agentctl | 0.81.9 | 0.81.10 | 11-01 |
| tool/agentctl | 0.81.10 | 0.81.11 | 12-01 |
| tool/agentctl | 0.81.11 | 0.81.12 | 13-01 |

## Facts found while planning

- **Timing** (0.80.0, 12 cores): 1,459 tests, 142 s wall alone, 194 s with `--coverage-path`.
  Summed test time 757 s, of which `test/chain/presentation/{run,review,phases,agents,gates,report}`
  is about 600 s for 231 cases; `run/preflight_test.dart` 61 s, `review/finding_fixer_test.dart`
  47 s, `gates/gate_runner_test.dart` 40 s. Flat slow files: `agentctl_codegen_test` 17 s,
  `check_gate_test` 14 s, `trusted_root_test` 12 s.
- **Why they are slow**: `chainFixture()` (`test/support/chain_run_harness.dart:155`) runs
  `Fixture.create()` (`test/_fixture.dart:104`, six git processes), copies `templates/` and
  `prompts/`, makes a bare origin and pushes; `chainRunScope` (:210) wires a real `GitRepository`,
  `Repo`, `Ledger`, `StatusFile` and `RunShLauncher` around FakeRunner, FakeGates
  (`chain_run_harness.dart:39`, `CheckGates` :83) and FakeGitHub. Every one of the 26 files
  calls it in `setUp`, even the few cases that never run the chain.
- **Coverage today**: `workspaceGate` (`lib/src/gates/presentation/workspace_gate.dart:33`) runs
  the agentctl suite only when `changes` touch `tool/agentctl/` (:102), through `_agentctlSuite`
  (:181: `dart analyze --fatal-infos`, then `runPackageTests` without coverage), cached by
  `GateCache` with `CacheEntry(hash)` (:113). `coverageThreshold = 90` (:12). Diff coverage
  (`lib/src/diff_coverage.dart`: `parseLcov` :57, `DiffCoverage` :87, `changedLines` :106) covers
  `packages/` and `apps/` only. `_packageTest` (`lib/src/flutter_tests.dart:288`) adds
  `--coverage` for Flutter packages only, under a `ponytail:` naming this feature.
  `dart test --coverage-path=<file>` writes lcov directly (package:test). Line coverage of the
  hand-written lib: 8,901 / 10,026 = 88.78 %; the 17 hand-written files missing from the report
  are interfaces and barrels with no executable line.
- **Gate result into the PR**: `renderChainPr` (`lib/src/orchestrator/pr_body.dart:14`) prints the
  last `chain-gate` ledger row's summary as `- chain: ✅ <summary>` (:62-67), so a summary suffix
  reaches the PR with no template change. The fixer's task text is in `ChainGate.greenOrFix`
  (`lib/src/chain/presentation/gates/chain_gate.dart`, "Coverage below 90 %").
- **Frontmatter**: `frontmatterFlag` (`lib/src/spec.dart:37`) reads booleans only;
  `setFrontmatterValue` (`lib/src/commands/spec_docs.dart`) writes any key (used by `featureStart`
  for `self_hosting`, `lib/src/feature/presentation/feature_start.dart:116`). `featureStart` runs
  `flutter pub get` and `just codegen` in the worktree after the requirements commit and before
  the final regenerate commit.
- **Commands**: `ChainGateCommand` (`lib/src/gates/presentation/commands/chain_gate_command.dart`)
  knows the topic (`arg(0)`). Every command resolves through `GetIt.instance`, so a command unit
  test registers into the global container and calls `GetIt.instance.reset()` in `tearDown`,
  dispatching with AgentctlRunner as `test/core/cli/agentctl_runner_test.dart` does.
  `test/core/cli/command_table_test.dart` pins the number of registered commands and their options.
- **Memory works**: `StatePaths`, `Ledger`, `StatusFile`, `InProgress`, `HaltRecord`, `readJson`,
  `writeAtomic` all take a `FileStore`; `StatusFile.read` does not (use `StatusFile.load(…, files:)`).
  `RunState.pendingOverride` is copied from `ctx.gateOverride` only by Preflight. `GateRunner`
  calls `dependenciesStale(ws)` (true without `/w/.dart_tool/package_config.json`) and
  `pubspecProblems` (a seeded root `pubspec.yaml` reads as changed unless `git show` answers it).
- **Mocks**: mocktail is a dev dependency; `test/support/mocks.dart` has mocks of the interfaces
  only and one user (`test/workspace/data/repositories/config_repository_test.dart`, 98 lines,
  the exemplar). No test yet mocks a concrete collaborator class.
- **Untested today**: `LadderAttempt`, `Arbiter`, `ReviewDiffs`, ReviewBook, RunRecords,
  `RunAccess.nextUnit`, `GateOverride.problem`, `step_scope.dart`.
- **Existing replacements** (D22) the deletion tables cite: `test/orchestrator_units_test.dart`
  (context floor, briefs, fingerprint), `test/plan/presentation/plan_check_test.dart` (A13/A16
  baselines), `test/stack_test.dart`, `test/restack_test.dart`, `test/tracking_test.dart`,
  `test/estimates_test.dart`, `test/feature_run_test.dart`, `test/board_test.dart`,
  `test/state_file_test.dart`, `test/orchestrator/ledger_test.dart`, `test/run_notes_test.dart`,
  `test/secrets_test.dart`, `test/workflow_git_test.dart`, `test/self_hosting_paths_test.dart`,
  `test/check_gate_test.dart`, `test/chain/domain/entities/finding_test.dart`,
  `test/chain/domain/entities/ladder_config_test.dart`, `test/chain/presentation/run/deps_applier_test.dart`.
- **Suite time in prose**: `workspace_gate.dart` ("about nine minutes", :179),
  `docs/guides/planning.md` (Self hosting, "about 9 minutes").

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-coverage_gate/` | Line coverage, lcov for pure Dart, the floor in the chain gate, `agentctl coverage`, feature-start writes the floor | tool/agentctl |
| 02 | `chains/02-make_room/` | Move the chain-run tests to `test/e2e/`; `just agentctl-coverage` (human) | tool/agentctl |
| 03 | `chains/03-agents_a/` | The RunUnit harness; BudgetGuard, AgentLauncher, Lessons | tool/agentctl |
| 04 | `chains/04-agents_b/` | Ladder, LadderAttempt, Arbiter | tool/agentctl |
| 05 | `chains/05-phases/` | StepPipeline and the phases | tool/agentctl |
| 06 | `chains/06-gates/` | GateRunner, ChainGate (+ the coverage brief), GateOverride, the green gate | tool/agentctl |
| 07 | `chains/07-review_a/` | ReviewBook, ReviewDiffs, Skeptic, ReviewPoster | tool/agentctl |
| 08 | `chains/08-review_b/` | FindingFixer, ReviewPipeline, GitHubReporter | tool/agentctl |
| 09 | `chains/09-run_a/` | RunAccess, RunSupport, Dependencies, Committer, RunRecords, HaltReporter | tool/agentctl |
| 10 | `chains/10-run_b/` | WrapUp, ChainRun | tool/agentctl |
| 11 | `chains/11-preflight/` | Preflight | tool/agentctl |
| 12 | `chains/12-commands_smoke/` | Command tests; the five smoke flows | tool/agentctl |
| 13 | `chains/13-cleanup/` | Delete the old end-to-end files; the layer test; docs (human) | tool/agentctl |

- 01-01 `LineCoverage` from an lcov report
- 01-02 Pure-Dart packages write lcov
- 01-03 A number from frontmatter
- 01-04 The chain gate reports and holds agentctl coverage
- 01-05 `agentctl coverage`
- 01-06 feature-start records the floor
- 02-01 Move the chain-run tests to test/e2e (human)
- 02-02 `just agentctl-coverage` (human)
- 03-01 RunUnit harness and BudgetGuard
- 03-02 AgentLauncher: spec, warm, runFixed
- 03-03 AgentLauncher: runAgent budgets and limits
- 03-04 AgentLauncher: crashes, watchdog, status
- 03-05 Lessons
- 04-01 Ladder: climbing
- 04-02 Ladder: the last rung and resuming
- 04-03 Ladder: retry, override, gate first
- 04-04 LadderAttempt
- 04-05 Arbiter
- 05-01 StepPipeline and the phase registration
- 05-02 DepsPhase
- 05-03 RedPhase
- 05-04 GreenPhase
- 05-05 SnapPhase and PolishPhase
- 05-06 CheckPhase
- 06-01 GateRunner: retries, timeouts, cache, override
- 06-02 GateRunner: status, protected paths, dependencies
- 06-03 ChainGate
- 06-04 The fixer brief names agentctl coverage
- 06-05 GateOverride
- 06-06 The green gate and the gate fingerprint
- 07-01 ReviewBook, overrides and golden links in the report
- 07-02 ReviewDiffs
- 07-03 Skeptic: groups
- 07-04 Skeptic: verdicts
- 07-05 ReviewPoster
- 08-01 FindingFixer: fixing
- 08-02 FindingFixer: deferring
- 08-03 ReviewPipeline: settling and posting
- 08-04 ReviewPipeline: conducting a review
- 08-05 GitHubReporter
- 09-01 RunAccess
- 09-02 RunSupport
- 09-03 Dependencies
- 09-04 Committer
- 09-05 RunRecords, Repo scope halt, halt state
- 09-06 HaltReporter: infra, crash, interrupt
- 09-07 HaltReporter: reportHalt
- 10-01 WrapUp
- 10-02 WrapUp: the stack and the actuals
- 10-03 ChainRun: the flow and exit codes
- 10-04 ChainRun: errors, interrupts, sync
- 11-01 Preflight: guards
- 11-02 Preflight: halt memory
- 11-03 Preflight: stacked chains
- 11-04 Preflight: restarts and the start commit
- 11-05 Preflight: the next unit and overrides
- 11-06 Preflight: GitHub and the board
- 12-01 Command argument checks
- 12-02 dev-env and estimates
- 12-03 Smoke: happy path, halt and resume, review fix
- 12-04 Smoke: test dispute, self-hosted step
- 13-01 Delete the agents end-to-end files (human)
- 13-02 Delete the phases and gates end-to-end files (human)
- 13-03 Delete the review and report end-to-end files (human)
- 13-04 Delete the run end-to-end files (human)
- 13-05 The layer budget, the time and the coverage (human)
- 13-06 Docs (human)
