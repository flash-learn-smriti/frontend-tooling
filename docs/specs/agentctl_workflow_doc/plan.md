---
tags:
  - spec
topic: agentctl_workflow_doc
format: 4
---
# Agentctl workflow doc — plan

Requirement: [[specs/agentctl_workflow_doc/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (`agentctl_docs`).

Two [[specs/agentctl_workflow_doc/notes/human_chain|human chains]], every step `tdd: none` on
`tool/agentctl`. Chain 01 writes one [[specs/agentctl_workflow_doc/notes/concept_note|concept note]]
per step and, in the same commit, replaces every restatement of it elsewhere with a link. Chain 02
reshapes the hub, narrative and history notes, and fixes `tool/agentctl/AGENTS.md` and the stale
text outside `docs/`. Each step's **Do** says what moves and what is corrected. The corrections
come from **Facts found while planning** below, which is the audit of every doc against the code.

## Decisions

- [[specs/agentctl_workflow_doc/notes/d1_family_notes|D1 — One note per concept family]]
- [[specs/agentctl_workflow_doc/notes/d2_ownership|D2 — planning.md owns the plan, the notes own the run]]
- [[specs/agentctl_workflow_doc/notes/d3_existing_notes|D3 — Existing notes keep their names]]
- [[specs/agentctl_workflow_doc/notes/d4_chains|D4 — Two vertical human chains]]
- [[specs/agentctl_workflow_doc/notes/d5_decisions_log|D5 — The decision log is marked superseded, not rewritten]]
- [[specs/agentctl_workflow_doc/notes/d6_outside_docs|D6 — Stale text outside docs/ is fixed too]]
- [[specs/agentctl_workflow_doc/notes/d7_stale_list|D7 — The audited list replaces the named one]]
- [[specs/agentctl_workflow_doc/notes/d8_config_keys|D8 — Name config keys, not their values]]
- [[specs/agentctl_workflow_doc/notes/d9_note_shape|D9 — What a concept note holds]]
- [[specs/agentctl_workflow_doc/notes/d10_spec_notes_history|D10 — Spec notes stay as history]]
- [[specs/agentctl_workflow_doc/notes/d11_architecture|D11 — The architecture note and AGENTS.md]]
- [[specs/agentctl_workflow_doc/notes/d12_requirement_three|D12 — Requirement 3 keeps its wording]]
- [[specs/agentctl_workflow_doc/notes/d13_testing_guide|D13 — testing.md is touched only where it contradicts]]
- [[specs/agentctl_workflow_doc/notes/d14_sandbox_findings|D14 — The sandbox findings stay dated history]]
- [[specs/agentctl_workflow_doc/notes/d15_versions|D15 — Versions and requirements]]
- [[specs/agentctl_workflow_doc/notes/d16_code_is_truth|D16 — The code decides what is true]]
- [[specs/agentctl_workflow_doc/notes/d17_verify_by_grep|D17 — Each step proves its move with greps]]
- [[specs/agentctl_workflow_doc/notes/d18_link_order|D18 — Links only to notes that exist]]

## Facts found while planning

Code paths are under `tool/agentctl/lib/src/` unless they start with `tool/`, `docs/`, `.claude/`
or `justfile`. "Now" is what the code does; each line is a correction a step makes.

**Links and anchors**

- `docs-check` (`gates/presentation/docs_check.dart`) checks every `docs/**/*.md` except
  `_templates/`, ignores code spans, fences and comments, and matches a `#Heading` on the whole
  normalised heading, with no prefix match. `workflow` is a hard-coded top folder, and
  subfolders are allowed. Note names outside `specs/` must be unique.
- Inbound links that a change to the target files could break: `home.md` 4, `guides/testing.md`
  6, `guides/onboarding.md` 4, `guides/documentation.md` 2, specs' `plan.md` 26 (25 are a bare
  `[[planning]]`), spec notes 3 (`settings_shell/notes/d32_agentctl_github_tracking` →
  `workflow_git_and_github#Board`), `milestones/orchestrator_v5` 1, `sources/obsidian-vault-research` 2.
- Headings linked from outside a file: `planning#Step size`, `#Self hosting`, `#A chain run`,
  `#Halts, resuming, rolling back`, `#Step files`, `#The spec folder`,
  `#Dependencies and versions`, `#Milestones` (skill prose); `workflow_git_and_github#Board`,
  `#Restack`; `workflow_reporting_and_docs#Estimates and the drift report`, `#Templates`,
  `#Lessons log`, `#Run notes`; `workflow_roles_and_models#Escalation ladder` (from terminology
  only); `workflow_sandbox_findings#Findings that shape the design`; 27 distinct
  `workflow_decisions#W…` headings, of which only W50 is linked from outside `docs/workflow/`.
- Outside the vault, nothing checks: `.claude/skills/plan-feature/SKILL.md` (wikilinks to
  `planning#Dependencies and versions`, `#Self hosting`, `#Step size`), `.claude/agents/plan-critic.md`,
  `.claude/skills/plan-milestone/SKILL.md`, root `AGENTS.md`, `README.md` (→ `feature_runbook.md`),
  `justfile` comments, `tool/agentctl_trusted.sh`, `agents/domain/agent_settings.dart` (→
  `workflow_sandbox_findings.md`). No Dart code reads any of these docs. The only doc a brief
  inlines is `docs/guides/testing.md#Harness pitfalls` (`step_brief.dart`).
- `planning.md` links seven spec notes: `orchestrator_v3/notes/{milestone_note,estimates,human_chain}`,
  `edit_agentctl/notes/{refactor_mode,trusted_root,self_hosting}`, `agentctl_amend_spec/notes/amendment_limits`.

**Gates**

- Gate classes: `gates/presentation/{red_gate,green_gate,polish_gate,check_gate,quick_gate,workspace_gate,snap_gate,bench_gate,docs_check}.dart`;
  commands in `gates/presentation/commands/`.
- `check` halts without a fixer on `outside_packages`, `undeclared_images`, `lost_cases`,
  `weakened_tests` and `pubspec_edits` (`CheckPhase._humanOnlyCheck`). Its fixer also takes
  `failing_cases` (refactor) and `outside_files`.
- The chain gate (`workspace_gate.dart`): under self hosting it adds `agentctl_coverage`,
  `--fatal-infos` and the full suite. A test failing at the chain base is `failing_at_base`. A
  red `tool/agentctl` halts without a fixer when not self hosting (`humanOnlyFailures` in
  `gates/domain/human_only_failures.dart`).
- `enforcement` rule 11 says `step_gate_minutes` 15. The code default is 15, but
  `tool/agentctl/config.yaml` sets 40, so name the key only (D8).
- A gate verdict can be overruled once (`GateOverride`, `chain/domain/gate_override.dart`), so
  `workflow_terminology`'s "the only thing that decides a transition" needs that exception.

**Phases**

- `phases` in `workspace/domain/trailers.dart` lists the phase values, including `start`, `deps`,
  `amend`, `red-fix`, `check-fix` and `plan`. `workflow_resumability`'s trailer block and
  `workflow_terminology` both lack `deps` and `amend`.
- `tdd: refactor` skips red (`hasRed`, `chain/presentation/run/run_access.dart`); `characterize`
  runs red and skips green (`GreenPhase.appliesTo`). `workflow_chain_run`'s state diagram shows
  neither, nor the `amend` path.
- Polish commits its own `Agent-Phase: polish`. The terminology worked example skips that commit.
- `feature_runbook` §5 lists "red → green → (snap) → polish → check" without `deps`.

**tdd modes**

- Under `tdd: refactor` the implementer may edit, move and split tests (`AGENT_TDD` in
  `tool/agentctl/hooks/pre_edit.sh`; the refactor brief in `green_phase.dart`). This contradicts
  `workflow_roles_and_models` ("never tests"), `workflow_enforcement` rule 8 ("the implementer
  never touches tests"), `workflow_chain_run` ("It can't edit tests") and `testing.md` ("Tests
  are frozen once red is committed").
- `plan-check` does not enforce "characterize changes no `lib/` file". It only rejects
  `stubs:` and allows a non-empty `files:` (`plan/domain/step_rules.dart`).

**Roles**

- `agents/domain/roles.dart` and `tool/agentctl/prompts/` define `plan-amender` (Opus, medium),
  `diagnostician` (Opus, high, read-only, `Arbiter.diagnose`) and `lesson-scribe` (Haiku, low,
  `Lessons.appendLessons`). The roles table lacks all three. `scribe` writes the PR narrative
  (`WrapUp.narrative`) and merges lessons past the cap (`Lessons.capLessons`). Lesson entries
  come from `lesson-scribe`, so `workflow_reporting_and_docs`'s "Haiku scribe" is wrong.
- `prompts/_base.md` is used when `budgets.system_prompt: replace`, and no doc says so.
- There is no Stop hook (`agentSettings`, `tool/agentctl/hooks/`). The implementer row's "Stop
  hook: planned tests must pass" is wrong.
- The quality reviewer runs once per batch, not once per chain. The test-writer also writes
  `dart_test.yaml` in red. Read-only roles are refused every edit and limited to reading
  commands (`pre_bash.sh`).
- `workflow_not_included` says "Opus review at chain end". The reviewers are Sonnet.

**Ladder and budgets**

- After a dispute or `agent_blocked` the ladder climbs after one attempt, not two
  (`disputeOrClimb`, `chain/presentation/agents/ladder.dart`).
- The test-writer starts at rung 2 (`roles: test-writer: {start_rung: 2}` in `config.yaml`),
  against `agentic_workflow` requirement 3 (D12).
- Under self hosting `config.yaml` comes from the trusted root, so the runbook's "raise
  `budgets:`" has no effect until merged into `dev`.

**Disputes**

- The test-writer at red and the fixer at check are arbitrated too (`GateDisputes.settle`,
  `Arbiter.arbitrateGate`, `arbitrated: true`). Only the lint-fixer, the chain-gate fixers, the
  review fixers and red-fix ride on the gate result (`Ladder.disputeKey`).
  `workflow_roles_and_models` says "the implementer's goes to the arbiter. Anyone else's rides
  on the failed gate result", which is wrong.
- `disputes_per_step` allows two, so the third halts. `feature_runbook`'s "Second test
  dispute" row is wrong. Other halts the runbook doesn't list: a second `spec_wrong` in a step,
  a refused amendment, and two non-arbitrated disputes in a row.
- Overridable halts (`overridable: true`) also include stuck halts (`Ladder.noProgress`), a gate
  dispute past `disputes_per_step` (`GateDisputes.settle`), and a red or check spec-defect halt
  (`SpecDisputes.amend`). `workflow_resumability`'s "(a spent ladder, two disputes in a row)"
  understates the list.

**Amendment**

- `amendableKeys` = `tests`, `deps`, `files`, `passes_at_red` and `amendLineLimit` = 40 are in
  `plan/domain/amendment_rules.dart`; the one-per-step check is in `spec_disputes.dart`. After an accepted amendment green continues with a
  red-fix (`GreenPhase.run`, case `spec_wrong`). `workflow_chain_run`'s `sp --> halt` edge is
  wrong. No W decision exists; the limits are `specs/agentctl_amend_spec/notes/amendment_limits`.

**Review**

- Each stage (spec, then quality) runs its own reviewers, skeptic, posting, fixes, chain gate
  and `Agent-Phase: review` commit (`ReviewPipeline.runReview`, once per stage from
  `ChainRun._run`). The chain-run flowchart shows one pipeline.
- A quality batch whose reviewer overruns is reviewed again in two halves (`conductReview`).
  Batches are `ReviewDiffs._batchLimit` characters.

**Declared dependencies**

- `post_edit.sh` lost pub get in #435. Today `pre_edit.sh` and `pre_bash.sh` deny pubspec writes
  and `pub get/add/remove`, and `DepsPhase` (`chain/presentation/phases/deps_phase.dart`)
  applies `deps:`. `planning.md` ("pub remove, then one pub add with the upgrades and adds") and
  `workflow_chain_run` ("one `pub add` per package … `agentctl deps`") word it differently.
  State it once.
- `just step-deps` needs `TOPIC=` and `STEP=`.

**Protected paths**

- `protectedPaths` (`workspace/domain/protected_paths.dart`) holds `tool`, `.claude`, `.github`,
  `docs`, `justfile`, `CLAUDE.md`, `AGENTS.md`, `melos.yaml`, `analysis_options.yaml` and
  `pubspec.yaml`. On top of those, every `**/analysis_options.yaml`, every pubspec, lock and
  overrides file, and `docs/specs/*` are denied (`agent_settings.dart`, `pre_edit.sh`).
  `isProtectedPath(selfHosting:)` opens `tool/agentctl` except its `analysis_options.yaml`.
  `planning.md` lists five paths in *Human chains* and six in *Rules*, and both say agents can
  never write `tool/`.
- Rule 8's "only `packages/` and `apps/`" omits `tool/agentctl` under self hosting. Rule 3:
  under self hosting `post_edit.sh` also analyzes `tool/agentctl/*`. Rule 13: `pre_bash.sh`
  points agents at `dart run tool/agentctl/bin/gen.dart <package>`, not `agentctl gen`.

**Self hosting**

- Only `chain` re-runs (once, on 75 or 3). `feature-run` loops on 75 (up to 10 times) and
  re-runs on 3 inside `featureRun` (`feature/domain/stack.dart`). `restack`, `gh-sync`,
  `publish-plan`, `progress`, `status`, `rollback` and `feature-finish` call `{{TRUSTED}}` once.
  `workflow_enforcement`'s recipe paragraph is wrong on both counts.
- `snapshotTooling(root:)` is in `gates/domain/gate_tooling.dart`. The trust-boundaries diagram's
  "tooling … from HEAD" and "`tool/` read only" ignore the trusted root.
- `planning.md`'s "about 35 seconds" for the suite contradicts finding 30 (7 min), so drop the
  duration (D8). `_namesNoTestFile` (`plan/domain/step_size_rules.dart`) requires only a `.dart`
  argument. "The first change that turns this on is a human chain" is history.

**Architecture**

- `lib/src/orchestrator/` and `lib/src/commands/` are gone. `lib/src/` is now `core` plus eight
  areas. The run is `ChainRun` (`chain/presentation/chain_run.dart`) with `Preflight`, `RunUnit`,
  the `Phase` classes, `Ladder`, `ReviewPipeline` and `WrapUp`; the composition is in
  `core/di/{injection,chain_run_root}.dart`. Commands go through `AgentctlRunner`
  (`core/cli/agentctl_runner.dart`) and `@Injectable(as: AgentctlCommand)`. GitHub is
  `github/data/datasources/gh_command.dart` and `github/data/repositories/*`. Tests: `test/e2e/`
  smoke flows on `test/support/chain_run_harness.dart`; `test/support/fake_github.dart` replaced
  `test/_fake_github.dart` (#289); a legacy `test/orchestrator/` folder remains.
- `workflow_enforcement` cites `Workspace.git`, while `tool/agentctl/AGENTS.md` says git goes
  only through `GitRepositoryInterface`. Name the interface.

**Planning guide**

- `planIssues` (`plan/domain/plan_rules.dart`) rejects only format < 2 and accepts any format ≥ 4
  as format 4. From format 3, the chain's first step on each package must set `version:`, human
  steps included (`stepVersionIssues`).
- The brief estimate is `cases × plannedCaseChars` per unwritten test file (`briefTokens`,
  `agents/domain/step_brief.dart`), not 6 × 1,200. `sizeIssues` also checks
  `testWriterBriefTokens`, which includes the exemplar and the harness section. Human steps skip
  `sizeIssues`. A `characterize` step may have an empty `files:`. `plan-check` never requires
  `exemplar:` (`_exemplarIssues` only validates one that is present).

**Lifecycle, runbook, reporting, history**

- Preflight restacks first and then checks the stack (`Preflight.preflight`: `restack`, then
  `stackBase`), and refuses a human chain. `workflow_chain_run` has the order reversed.
- The runbook's "main checkout is clean" is wrong: preflight checks the feature worktree
  (`repo.pending()`), and allows uncommitted changes when resuming, with `RETRY` or with an
  override. The runbook never mentions `SELF_HOSTING=1`, `just step-deps`, `gh-sync`,
  `migrate-notes`, `dev-env`, `agentctl-coverage` or `status` (Quick reference).
- `agentic_workflow`'s recipe list lacks `status`, `gh-sync`, `step-deps`, `migrate-notes`,
  `dev-env`, `docs-check`, `docs-setup`, `goldens`, `bench`, `bench-baseline`, `agentctl-test` and
  `agentctl-coverage`. Its "findings 1–25" should be 30.
- `workflow_reporting_and_docs` *Templates* lacks `review-summary.md` (`review_poster.dart`).
  `docs/_templates/` holds `spec_requirements`, `spec_note`, `spec_behaviour`, `spec_decision`,
  `guide`, `milestone` and `source`; only `spec_requirements` is read by code, by both `just
  spec` and `feature-start`.
- `workflow_git_and_github`'s chain PR body list lacks the *Deferred findings* and *Overrides*
  sections (`templates/chain-pr.md`).
- `workflow_not_included`: no agent gets an MCP server (`--strict-mcp-config`;
  `enabledPlugins: {dart-lsp@smriti: false}` in `agent_settings.dart`), against its
  "flutter/agent-plugins" line.
- `workflow_sandbox_findings` finding 29 names `probeNestedUserns`; the code is now
  `ProcessControl.nestedUsernsBlocked()`. Finding 30 is missing from *Findings by theme*.
- W entries that a concept note contradicts, to be checked one by one in 02-05: W17 (one
  dispute per step; already annotated as revised by W66), W55 (goals), W58 (tooling from HEAD,
  revised by the trusted root, still true without self hosting), W15 and W16 where they name
  Opus review. W26 is already superseded by W57. Status lines read
  `*U · superseded by [[…]] · <date>*` or `*U · revised · <date>*`.

**Outside docs**

- `.claude/skills/plan-feature/SKILL.md`: "agents can never write those paths" (Human steps).
- `tool/agentctl/templates/feature-pr.md`: "the next chain won't start until the previous one is
  merged", which stacking contradicts (`stackBase` accepts a ready lower PR).
- `tool/agentctl/config.yaml`: `brief_tokens` comment "largest implementer brief of a format-2
  step". `tool/agentctl_trusted.sh`: "frontmatterFlag (tool/agentctl/lib/src/spec.dart)", now
  `plan/domain/spec.dart`. `agents/domain/roles.dart`: the `_workResult` comment "a frozen test
  or `tool/`".

## Follow-ups

Not done here (D6, D16); each is worth a small agent step in a later feature:

- `planIssues` accepts any `format:` ≥ 4 silently, and its error still says "set format: 2".
- `_namesNoTestFile` accepts any `.dart` argument, not only `_test.dart`.
- `plan-check` doesn't require `exemplar:`, though the skill asks for one.
- `plan-check` doesn't stop a `characterize` step from listing `files:`.
- `prompts/fixer.md` and `brief_fragments.dart` tell agents "a frozen test or `tool/`".

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.95.0 | 0.95.1 | 01-01 |
| tool/agentctl | 0.95.1 | 0.95.2 | 02-01 |

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-concepts` | One concept note per step, each restatement replaced by a link (human) | `tool/agentctl` |
| 02 | `chains/02-reshape` | Hub, narrative and history notes, AGENTS.md, stale text outside docs (human) | `tool/agentctl` |

**01 — concepts (human)**

- `01-01-gates.md` — `workflow_gates` (A1–A4).
- `01-02-phases.md` — `workflow_phases` (A2–A4).
- `01-03-tdd_modes.md` — `workflow_tdd_modes`, and the `testing.md` bullet (A2–A5).
- `01-04-roles.md` — `workflow_roles_and_models` as the roles note (A2–A4).
- `01-05-ladder.md` — `workflow_ladder`, with the budgets (A2–A4).
- `01-06-disputes.md` — `workflow_disputes` (A2–A4).
- `01-07-amendment.md` — `workflow_amendment` (A2–A5).
- `01-08-review.md` — `workflow_review` (A2–A4).
- `01-09-dependencies.md` — `workflow_dependencies` (A2–A4).
- `01-10-protected_paths.md` — `workflow_enforcement` and its protected-paths list (A2–A4).
- `01-11-self_hosting.md` — `workflow_self_hosting`, with the trusted root (A2–A5).
- `01-12-architecture.md` — `workflow_architecture`, replacing the Implementation table (A2–A4).

**02 — reshape (human)**

- `02-01-hub.md` — `agentic_workflow` and `home.md` (A1, A4).
- `02-02-run_and_glossary.md` — `workflow_chain_run` as the run's story, `workflow_terminology` as a glossary (A3, A4).
- `02-03-resume_and_runbook.md` — `workflow_resumability` and `feature_runbook` (A3, A4).
- `02-04-reporting_and_github.md` — `workflow_reporting_and_docs` and `workflow_git_and_github` (A4).
- `02-05-history.md` — `workflow_decisions`, `workflow_sandbox_findings`, `workflow_not_included` (A4, A7).
- `02-06-planning_and_agents_md.md` — the last pass on `planning.md`, and `tool/agentctl/AGENTS.md` (A5, A6).
- `02-07-outside_docs.md` — the skill, the plan-critic, the template and three comments (A8).
