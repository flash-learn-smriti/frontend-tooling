---
tags:
  - spec
topic: agentctl_amend_spec
format: 4
---
# Agentctl amend spec — plan

Requirement: [[specs/agentctl_amend_spec/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (`plan_amendment`).

Chains 01–07 are agent chains on `tool/agentctl` under `self_hosting: true` (D1). Chain 08 is a
[[specs/agentctl_amend_spec/notes/human_chain|human chain]] for `docs/` and runs last. The gate fixes (chains 01–03) land before the
amendment wiring (D16). Every agent run executes the trusted root, so this feature's own runs keep
today's gates and halts until it merges into `dev`.

- What is amended, and how: [[specs/agentctl_amend_spec/notes/amendment|Amendment]],
  [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]], [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]].
- Who does it: [[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]], [[specs/agentctl_amend_spec/notes/plan_checker|PlanChecker]],
  [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]], [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]],
  [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]], [[specs/agentctl_amend_spec/notes/green_phase|GreenPhase]].
- What the agents read afterwards: [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]].
- The gate fixes: [[specs/agentctl_amend_spec/notes/agent_changes|agent changes]], [[specs/agentctl_amend_spec/notes/budget_guard|BudgetGuard]],
  [[specs/agentctl_amend_spec/notes/base_failures|base failures]], [[specs/agentctl_amend_spec/notes/review_split|review split]].

## Decisions

- [[specs/agentctl_amend_spec/notes/d1_self_hosting|D1 — self hosting]]
- [[specs/agentctl_amend_spec/notes/d2_role|D2 — the role]]
- [[specs/agentctl_amend_spec/notes/d3_result_shape|D3 — the result shape]]
- [[specs/agentctl_amend_spec/notes/d4_limits|D4 — what an edit may touch]]
- [[specs/agentctl_amend_spec/notes/d5_line_count|D5 — counting changed lines]]
- [[specs/agentctl_amend_spec/notes/d6_sequence|D6 — the sequence]]
- [[specs/agentctl_amend_spec/notes/d7_deps_commit|D7 — amended deps get their own commit]]
- [[specs/agentctl_amend_spec/notes/d8_deps_add_only|D8 — what may only grow]]
- [[specs/agentctl_amend_spec/notes/d9_one_per_step|D9 — one amendment per step]]
- [[specs/agentctl_amend_spec/notes/d10_refusals|D10 — refusals halt as today]]
- [[specs/agentctl_amend_spec/notes/d11_issue|D11 — the amended issue]]
- [[specs/agentctl_amend_spec/notes/d12_resume|D12 — resume]]
- [[specs/agentctl_amend_spec/notes/d13_fresh_step|D13 — the amended step reaches every phase]]
- [[specs/agentctl_amend_spec/notes/d14_prompts|D14 — the prompts]]
- [[specs/agentctl_amend_spec/notes/d15_docs|D15 — docs]]
- [[specs/agentctl_amend_spec/notes/d16_chains|D16 — chains and versions]]
- [[specs/agentctl_amend_spec/notes/d17_plan_check|D17 — the plan-check]]
- [[specs/agentctl_amend_spec/notes/d18_test_harness|D18 — test harness]]
- [[specs/agentctl_amend_spec/notes/d19_gate_disputes|D19 — gate disputes are arbitrated]]
- [[specs/agentctl_amend_spec/notes/d20_gate_arbiter|D20 — the gate arbiter]]
- [[specs/agentctl_amend_spec/notes/d21_spec_disputes|D21 — one place acts on spec_wrong]]
- [[specs/agentctl_amend_spec/notes/d22_net_changes|D22 — the check gate judges the net change]]
- [[specs/agentctl_amend_spec/notes/d23_scope_exemptions|D23 — the barrel and the part library]]
- [[specs/agentctl_amend_spec/notes/d24_budget_reset|D24 — a human commit resets the phase budget]]
- [[specs/agentctl_amend_spec/notes/d25_phase_capped_kill|D25 — a phase-capped kill names the phase budget]]
- [[specs/agentctl_amend_spec/notes/d26_ignore_in_strings|D26 — ignore comments in strings]]
- [[specs/agentctl_amend_spec/notes/d27_base_failures|D27 — failures that predate the chain]]
- [[specs/agentctl_amend_spec/notes/d28_lessons_cap|D28 — the lessons cap is hard]]
- [[specs/agentctl_amend_spec/notes/d29_review_split|D29 — an overrun review batch is reviewed in halves]]

## Facts found while planning

Paths are under `tool/agentctl/`.

- The ruling switch is in `GreenPhase.run` (`lib/src/chain/presentation/phases/green_phase.dart:162-178`):
  - `spec_wrong` calls `openSpecDefect` (`:226-259`) and throws `Halt('<id> green', 'the arbiter
    ruled the spec wrong; a spec-defect issue is open', details: text)`;
  - `test_wrong` calls `redFix` (`:185-224`);
  - anything else continues with the ruling.
  No test covers `spec_wrong` today.
- The ruling is the local `ruling` (`green_phase.dart:69`), so a resumed green loses it. `red-fix`
  is not a unit of `RunAccess.nextUnit()` (`lib/src/chain/presentation/run/run_access.dart:145-165`),
  so a run stopped before its red-fix resumes straight into green.
- `disputes.json` (`StatePaths.disputes`, `lib/src/orchestrator/paths.dart:98`) holds, per chain
  and step, a list of `{dispute, ruling}`. `RunRecords.disputes()` and `saveDisputes()` are at
  `lib/src/chain/presentation/run/run_records.dart:39-50`. The dispute count reads it
  (`green_phase.dart:135-152`), so it survives a resume.
- The arbiter is a fixed role (`lib/src/orchestrator/roles.dart:164-176`, sonnet/high) launched by
  `AgentLauncher.runFixed` (`lib/src/chain/presentation/agents/agent_launcher.dart:91`), which
  halts on a null `structured`. Its brief is built in `Arbiter.arbitrate`
  (`lib/src/chain/presentation/agents/arbiter.dart:100-141`) around
  `stepContext(ws, plan, s, role(...), budgets:)` (`lib/src/agents/domain/step_brief.dart:64`).
- `roles.dart` has `_object`, `_str` and `_enum` but no array helper (`:75-90`). `writeSettings`
  loops over `roles.values` (`lib/src/agents/domain/agent_env.dart:86`), so a new role gets its
  settings file by itself.
- Uncommitted `docs/` changes halt the next agent or gate run: `RunSupport.requireProtected` runs
  after every launch (`agent_launcher.dart:219`) and gate (`lib/src/chain/presentation/gates/gate_runner.dart:192`).
  Wrap-up shows the pattern: write, then commit before any agent (`lib/src/chain/presentation/run/wrap_up.dart:73-99`).
- `Repo.commit` filters the pending changes by `scope.include` first, then halts on any included
  change outside `scope.allowed` (`lib/src/orchestrator/repo.dart:240-262`), so a change it doesn't
  include never halts it. That is how the deps commit
  leaves the edited step files for the amend commit.
- `Committer.commitPhase` returns the new HEAD's sha and takes a `body`
  (`lib/src/chain/presentation/run/committer.dart:47`). The `phases` set in
  `lib/src/orchestrator/trailers.dart:30-49` is documentation only.
- The run loads `plan` and `chain` at preflight into `RunState`, with setters on `RunAccess`
  (`run_access.dart:51-55`). `ChainRun` iterates `chain.steps` as it was at the start
  (`lib/src/chain/presentation/chain_run.dart:127`), and `StepPipeline.run` passes one `Step` to
  every phase (`lib/src/chain/presentation/phases/step_pipeline.dart:25-34`).
- `Step` has no writer: `Step.parse` (`lib/src/plan/domain/entities/step.dart:29`) fills `fields`
  and `body`, and a parse problem lands in `issues`. `Step.deps` (`:117`) gives `PackageDeps{add,
  remove}` per package.
- `planIssuesAtBase` (`lib/src/plan/domain/plan_rules.dart:17`) takes no git for a format-2 plan.
  Preflight calls it with its done set (`lib/src/chain/presentation/run/preflight.dart:95-111`);
  `planIssues` reads only `forbidGlobal` and `budgets` from the config (`plan_rules.dart:54,69`).
- The check gate's pubspec guard reads `agentChanges` (`lib/src/step_context.dart:122`), which
  skips `human` and `deps` commits.
- `DepsApplier.apply(Step)` (`lib/src/chain/presentation/run/deps_applier.dart:24`) runs `pub
  remove`, `pub add` and the `version:` rewrite of the step it is given, restoring the pubspecs on
  failure. `DepsPhase` commits with `trailersFor('deps', …)`
  (`lib/src/chain/presentation/phases/deps_phase.dart:59-71`).
- `gh issue create` fails on an unknown label. `workflowLabels`
  (`lib/src/orchestrator/github.dart:29-42`) is created by `publish-plan`, and mid-run by
  `GitHubReporter.ensureLabel` (`lib/src/chain/presentation/report/github_reporter.dart:164`).
  `FakeGitHub.createIssue` (`test/support/fake_github.dart:268`) does not record labels.
- Test harness: `RunUnit` (`test/support/run_unit.dart`) holds a format-2 plan of 01-01 and 01-02
  over a `MemoryFileStore`. Mocks are in `test/support/mocks.dart`, and builders in
  `test/support/plan_builders.dart`. `green_phase_test.dart` is 318 lines, so it can't be an
  exemplar.
- The check phase halts before any fixer on `outside_packages`, `undeclared_images`, `lost_cases`,
  `weakened_tests` and `pubspec_edits` (`CheckPhase._humanOnlyCheck`,
  `lib/src/chain/presentation/phases/check_phase.dart`), but not on `outside_files`: a fixer climbs,
  and its brief never names `outside_files`. The red and check ladders are not `arbitrated`, so a
  `test_dispute` there feeds the next rung and a second one in a row halts
  (`Ladder.climb`'s `disputeOrClimb`, `lib/src/chain/presentation/agents/ladder.dart`).
- `LadderAttempt.attempt` returns an arbitrated dispute before it runs the gate
  (`lib/src/chain/presentation/agents/ladder_attempt.dart`), so the arbiter of a gate dispute
  needs a gate run of its own. A `_workResult` dispute has only `summary` and `notes`
  (`roles.dart`).
- `Repo.commit` may commit with nothing staged (`--allow-empty`, `lib/src/orchestrator/repo.dart`),
  so a check-fix commit after a gate-first pass is harmless.
- `StepPipeline.run` gives `gateFirst` to the first phase run only, when the step's last commit is
  `human` (`step_pipeline.dart`).
- `StepContext.agentChanges` (`lib/src/step_context.dart`) unions each non-human, non-deps step
  commit's `changesIn`, keeping a path's latest status, so a reverted file stays listed.
  `changesSince(rev)` is `git diff --name-status <rev>` plus untracked files, the net change
  (`lib/src/workspace/data/repositories/git_repository.dart`).
- The check gate's `_handWritten` (`lib/src/gates/presentation/check_gate.dart`) exempts only the
  package barrel `lib/<name>.dart`; a bloc's `barrel.dart` is held to `files:`, although
  `planning.md` says it needn't be listed. `_importsOnly` uses `withoutDirectives`
  (`lib/src/dart_source.dart`) and applies only to `tdd: refactor`.
- `BudgetGuard.runs(key)` and `spent(key)` read every ledger agent row of the key, across runs
  (`lib/src/chain/presentation/agents/budget_guard.dart`). Rows carry a `ts`; `TrailerCommit` has
  no time, and `parseLog` (`lib/src/orchestrator/trailers.dart`) reads `%H%x1f%s%x1f%B%x1e`.
  `runAgent` caps a launch at `min(runTokens, phase remainder)`
  (`lib/src/chain/presentation/agents/agent_launcher.dart`), and a kill at either is
  `budget_exceeded`, which `LadderAttempt` counts as an overrun naming `run_tokens`.
- `isIgnoreComment` is a plain regex on one added line, called only by `polishVerify`
  (`lib/src/commands/polish.dart`); `stubCount` skips strings and comments with the private
  `_codeMask` (`lib/src/dart_source.dart`).
- `workspaceGate` (`lib/src/gates/presentation/workspace_gate.dart`) runs every package's tests on
  the current tree only; `GateCache` stores passes, never failures. `ChainGateCommand` reads
  `AGENT_CACHE_DIR` (`lib/src/gates/presentation/commands/chain_gate_command.dart`).
  `TestRun(exitCode, tests, loadErrors, rawTail)` and `TestOutcome(name, file)` are in
  `lib/src/flutter_tests.dart`. Gates run in a sandbox that mounts the git common dir read-only
  (`sandbox/run.sh`), so no gate can `git worktree add`; and a presentation file may not import a
  data file (`importIssues`, `lib/src/core/layout/layout_rules.dart`).
- Wrap-up's lessons commit follows the chain gate (`chain_run.dart`), and `capLessons`
  (`lib/src/chain/presentation/agents/lessons.dart`) keeps any merge with fewer entries, even one
  still over `lessonsFileCap`, which `test/guide_docs_test.dart` pins for the test-writer file.
- A fixed role's run killed past its limit returns `structured: null`, and `runFixed` halts on it
  (`agent_launcher.dart`). Quality batches are `B<n>` by position (`reviewBatches`,
  `lib/src/chain/domain/review_batches.dart`), `ReviewDiffs.unitDiff` parses the number only
  (`lib/src/chain/presentation/review/review_diffs.dart`), and done batches are skipped by the
  review state's `reviewed` list (`review_pipeline.dart`). Each key has its own phase budget.
- `test/commands/green_test.dart` is a gate test over `MemoryFileStore` and
  `MockGitRepositoryInterface`; `test/check_gate_test.dart` (872 lines) runs on a real `Fixture`.
- `tool/agentctl/pubspec.yaml` is at `0.83.3`; `green_phase.dart` is 260 lines, `roles.dart` 278,
  `agent_launcher.dart` 353 and `review_pipeline.dart` 250, against the 400-line cap.

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.83.3 | 0.84.0 | 01-01 |
| tool/agentctl | 0.84.0 | 0.85.0 | 02-01 |
| tool/agentctl | 0.85.0 | 0.86.0 | 03-01 |
| tool/agentctl | 0.86.0 | 0.87.0 | 04-01 |
| tool/agentctl | 0.87.0 | 0.88.0 | 05-01 |
| tool/agentctl | 0.88.0 | 0.89.0 | 06-01 |
| tool/agentctl | 0.89.0 | 0.90.0 | 07-01 |
| tool/agentctl | 0.90.0 | 0.90.1 | 08-01 |

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-check_scope` | The check gate judges the net change; the bloc barrel and the part library | `tool/agentctl` |
| 02 | `chains/02-gate_fixes` | Budget reset and halt text, ignores in strings, failures at the chain base, the lessons cap | `tool/agentctl` |
| 03 | `chains/03-review_split` | An overrun quality batch is reviewed in halves | `tool/agentctl` |
| 04 | `chains/04-amend_rules` | The amendment and every limit on it, as pure functions | `tool/agentctl` |
| 05 | `chains/05-amender` | The role, its prompt, the in-process plan-check, propose and apply | `tool/agentctl` |
| 06 | `chains/06-green_wiring` | The issues, SpecDisputes, the green phase's amend path, resume, the smoke flow | `tool/agentctl` |
| 07 | `chains/07-gate_disputes` | Red and check disputes arbitrated and amended, resume, the smoke flow | `tool/agentctl` |
| 08 | `chains/08-human_docs` | planning.md and the workflow docs (human) | `tool/agentctl` |

**01 — check scope**

- `01-01-net_changes.md` — The check gate judges what the step's agents changed, net of the step base (A20).
- `01-02-bloc_barrel.md` — A barrel.dart beside a listed file is in the step's scope (A21).
- `01-03-part_library.md` — An import-only edit of a listed part's library is in scope (A22).

**02 — gate fixes**

- `02-01-commit_time.md` — A run's commits carry their committer time (A23).
- `02-02-budget_reset.md` — A human commit resets the phase budget of its step (A23).
- `02-03-phase_capped_kill.md` — A run killed at the rest of the phase budget halts naming the phase budget (A24).
- `02-04-ignore_in_strings.md` — An ignore inside a string literal is no ignore comment (A25).
- `02-05-predating_failures.md` — Which failing tests already failed at the chain base (A26).
- `02-06-base_runs.md` — Run test files at the chain base in a throwaway extract (A26).
- `02-07-base_failures_gate.md` — The chain gate leaves out failures that predate the chain (A26).
- `02-08-lessons_cap.md` — Wrap-up keeps every lessons file within its cap (A27).

**03 — review split**

- `03-01-overrun_result.md` — runFixed can hand back a run that went over its token limit (A28).
- `03-02-batch_halves.md` — A review batch's halves, and the diff of each (A28).
- `03-03-split_batch.md` — A quality batch whose reviewer overruns is reviewed again in halves (A28).

**04 — amend rules**

- `04-01-changed_lines.md` — Counting an edit's changed lines (A10).
- `04-02-amendment.md` — Amendment, parsed from the plan-amender's result (A12).
- `04-03-amendment_paths.md` — Which paths an amendment may edit (A6).
- `04-04-amended_keys.md` — An amendment keeps every frontmatter key but tests, deps, files and passes_at_red (A7).
- `04-05-tests_and_deps.md` — What tests: and deps: may become (A8).
- `04-06-grown_lists.md` — files: and passes_at_red: may only grow, files: within its cap (A8).
- `04-07-amended_body.md` — An amendment keeps the step's outline (A9).
- `04-08-amendment_issues.md` — Every limit of an amendment, and its size (A6, A7, A8, A10).

**05 — amender**

- `05-01-prompts.md` — The plan-amender's prompt, and the arbiter's (A19).
- `05-02-role.md` — The plan-amender role (A19).
- `05-03-plan_checker.md` — PlanChecker: plan-check of the spec on disk, in-process (A11).
- `05-04-propose.md` — PlanAmender.propose launches the plan-amender (A1, A12).
- `05-05-apply.md` — PlanAmender.apply writes, checks and commits an amendment (A2, A6, A11).
- `05-06-amended_deps.md` — An amendment's added deps are applied and committed first (A15).

**06 — green wiring**

- `06-01-spec_issues_move.md` — The spec-defect issue moves into SpecIssues.
- `06-02-not_amended.md` — The spec-defect issue names why the spec was not amended (A13).
- `06-03-amended_issue.md` — The amended issue (A3).
- `06-04-ruling_text.md` — The ruling text, built from a dispute entry (A3, A17).
- `06-05-fresh_step.md` — Every phase sees the step as the run state now holds it (A18).
- `06-06-spec_disputes.md` — SpecDisputes: a spec_wrong ruling amends the step, or halts as today (A1, A2, A3, A5, A13).
- `06-07-amend_on_spec_wrong.md` — A spec_wrong ruling in green amends the spec, then red-fixes (A1, A4, A13, A14).
- `06-08-resume.md` — A resumed green keeps its ruling and runs a pending red-fix (A16, A17, A32).
- `06-09-amend_smoke.md` — Smoke flow: a spec_wrong ruling amends and the chain finishes (A2, A3).

**07 — gate disputes**

- `07-01-gate_prompts.md` — The prompts of a gate dispute (A19).
- `07-02-gate_arbiter.md` — The arbiter rules a gate dispute from the gate's own result (A29).
- `07-03-gate_disputes.md` — GateDisputes settles a dispute of the red or the check gate (A29, A30, A31).
- `07-04-red_disputes.md` — A red-gate dispute is arbitrated, and an amendment re-runs the red gate (A29, A30, A31).
- `07-05-check_disputes.md` — A check-gate dispute is arbitrated, and an amendment re-runs the check gate (A29, A30, A31).
- `07-06-gate_resume.md` — A step whose last commit is an amend re-runs its next gate first (A32).
- `07-07-gate_smoke.md` — Smoke flow: red and check disputes amend the step and the chain finishes (A30).

**08 — human docs**

- `08-01-planning_guide.md` — planning.md describes the amendment and gate disputes.
- `08-02-planning_gate_fixes.md` — planning.md describes the gate fixes.
- `08-03-workflow_docs.md` — The workflow docs' spec-defect and budget lines.

## Feature-wide rules

- Every refusal is a `Left(String)` until `SpecDisputes`, the only place that opens an
  amendment's issue or throws its `Halt` (D10, D21).
- Issue and refusal texts are exactly those of the limits note; tests compare them whole or with
  `contains` of the whole text.
- Chains 04–07 change no code path but a dispute's, except the resume seeding (D12) and the
  fresh step (D13). Chains 01–03 change only the gate or budget they name.
