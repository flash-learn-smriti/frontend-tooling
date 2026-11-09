---
tags:
  - spec
topic: orchestrator_v3
format: 4
---
# Orchestrator v3 — plan

Requirement: [[specs/orchestrator_v3/requirements|requirements]]. Workflow: [[planning]]. Design hub: [[agentic_workflow]].

Four workflow upgrades: [[specs/orchestrator_v3/notes/linked_notes|linked notes]] that agents also receive, [[specs/orchestrator_v3/notes/stacking|stacked chains]], milestones with the [[specs/orchestrator_v3/notes/board|Smriti board]] and [[specs/orchestrator_v3/notes/estimates|estimates]], and property tests through [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

> [!important] Chains 01–04 are [[specs/orchestrator_v3/notes/human_chain|human chains]]
> They change `tool/`, `.claude/`, `docs/`, `justfile` and the root `pubspec.yaml`, which agents can never write. You run them in an interactive session, step by step, tests first. Chains 05–06 run through `agentctl` with `just feature-run TOPIC=orchestrator_v3` — the first stacked run.

> [!warning] Before chain 05
> After chain 01 merges, `git pull --ff-only` on `feat-orchestrator_v3` and re-run `just publish-plan TOPIC=orchestrator_v3` to create the chain 05–06 sub-issues. Add the **Draft** option to the Smriti board's Status field — from 03-01 on, `config.yaml` turns the board on and every preflight checks it.

## Decisions

- [[specs/orchestrator_v3/notes/d1_execution|D1 — Execution]]
- [[specs/orchestrator_v3/notes/d2_runner_human|D2 — runner: human]]
- [[specs/orchestrator_v3/notes/d3_spec_notes|D3 — Spec notes]]
- [[specs/orchestrator_v3/notes/d4_repeated_identifier_rule|D4 — Repeated-identifier rule]]
- [[specs/orchestrator_v3/notes/d5_briefs_inline_notes|D5 — Briefs inline notes]]
- [[specs/orchestrator_v3/notes/d6_acceptance_lines|D6 — Acceptance lines]]
- [[specs/orchestrator_v3/notes/d7_planner_updates|D7 — Planner updates]]
- [[specs/orchestrator_v3/notes/d8_stacking|D8 — Stacking]]
- [[specs/orchestrator_v3/notes/d9_merge_commits|D9 — Merge commits]]
- [[specs/orchestrator_v3/notes/d10_restack_triggers|D10 — Restack triggers]]
- [[specs/orchestrator_v3/notes/d11_feature_run|D11 — feature-run]]
- [[specs/orchestrator_v3/notes/d12_review_comments|D12 — Review comments]]
- [[specs/orchestrator_v3/notes/d13_chain_sub_issue_order|D13 — Chain sub-issue order]]
- [[specs/orchestrator_v3/notes/d14_board|D14 — Board]]
- [[specs/orchestrator_v3/notes/d15_config|D15 — Config]]
- [[specs/orchestrator_v3/notes/d16_transitions|D16 — Transitions]]
- [[specs/orchestrator_v3/notes/d17_milestone_planner|D17 — Milestone planner]]
- [[specs/orchestrator_v3/notes/d18_publish_idempotence|D18 — Publish idempotence]]
- [[specs/orchestrator_v3/notes/d19_feature_dependencies|D19 — Feature dependencies]]
- [[specs/orchestrator_v3/notes/d20_milestone_propagation|D20 — Milestone propagation]]
- [[specs/orchestrator_v3/notes/d21_estimates|D21 — Estimates]]
- [[specs/orchestrator_v3/notes/d22_re_estimate_and_actuals|D22 — Re-estimate and actuals]]
- [[specs/orchestrator_v3/notes/d23_estimate_tracking|D23 — Estimate tracking]]
- [[specs/orchestrator_v3/notes/d24_chain_dependencies|D24 — Chain dependencies]]
- [[specs/orchestrator_v3/notes/d25_tdd_characterize|D25 — tdd: characterize]]
- [[specs/orchestrator_v3/notes/d26_fuzz_library|D26 — Fuzz library]]
- [[specs/orchestrator_v3/notes/d27_learning_steps_codec|D27 — Learning-steps codec]]
- [[specs/orchestrator_v3/notes/d28_fuzz_targets|D28 — Fuzz targets]]
- [[specs/orchestrator_v3/notes/d29_comparisonkey_fix|D29 — comparisonKey fix]]
- [[specs/orchestrator_v3/notes/d30_where_tests_go|D30 — Where tests go]]
- [[specs/orchestrator_v3/notes/d31_staging|D31 — Staging]]
- [[specs/orchestrator_v3/notes/d32_versions|D32 — Versions]]

## Facts found while planning

Entities and components have their own notes: [[specs/orchestrator_v3/notes/chain_run|ChainRun]], [[specs/orchestrator_v3/notes/git_hub|GitHub]], [[specs/orchestrator_v3/notes/fake_git_hub|FakeGitHub]], [[specs/orchestrator_v3/notes/board|Board]], [[specs/orchestrator_v3/notes/agentctl_config|AgentctlConfig]], [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]], [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]], [[specs/orchestrator_v3/notes/gate_error|GateError]], [[specs/orchestrator_v3/notes/fsrs_card|FsrsCard]], [[specs/orchestrator_v3/notes/utc_date_time_converter|UtcDateTimeConverter]], [[specs/orchestrator_v3/notes/variant_content|VariantContent]]. Everything else:

### agentctl

- Protected paths: `protectedPaths` in `tool/agentctl/lib/src/orchestrator/agent_settings.dart` (sandbox `denyWrite` + Edit/Write deny), `tool/agentctl/hooks/pre_edit.sh` (only `packages/*`, `apps/*`, `pubspec.lock`), and `inStep` in `run_chain.dart` (commit scope). Root `pubspec.yaml` is not writable by agents.
- `just test` enumerates melos packages (`packages/**`, `apps/**`), so `tool/agentctl` is never in a goal gate; `just agentctl-test` = `cd tool/agentctl && dart analyze --fatal-infos && dart test`. `tool/agentctl` version is `0.4.3`.
- `Step` (`tool/agentctl/lib/src/spec.dart`) keeps every frontmatter key in `fields`; getters `_string` / `_strings`; there is no unknown-key check. `tddModes = {'strict', 'behaviour', 'none'}` in `spec.dart`.
- `planIssues` / `stepIssues` / `goalIssues` in `tool/agentctl/lib/src/commands/plan_check.dart` return `List<String>` of `'<path>: msg'`; plan-check never reads requirements.md; a test file must sit under a listed package's `test/`, and a package must resolve through `Workspace.packageDir` (a path like `tool/agentctl` works).
- `stepContext(ws, plan, step, role)` in `tool/agentctl/lib/src/orchestrator/briefs.dart` builds every step brief from `sections([...])`: the fenced step file, `decisionRows`, `acceptanceLines(requirements, citedExamples(stepText))` (first line only today) and `lessonsFor`. Nothing resolves wikilinks.
- `feature.dart`'s `_acceptanceFor` repeats the first-line-only regex for chain issues; `goalGreen` splits Goals rows on `|` (so no escaped-pipe links in the Goals table).
- `red()` in `tool/agentctl/lib/src/commands/red.dart` fails a step when no planned case fails (`'no planned case fails — nothing is pinned by these tests'`) and collects `libChanges` from uncommitted non-test Dart files.
- Preflight's previous-chain check (`run_chain.dart`, `preflight()`) requires `findPr(head: feat-<t>--<prev>, base: feat-<t>)` to be MERGED; branch creation uses `baseRef` = `origin/feat-<t>`; it rebases when `baseRef` isn't an ancestor and pushes with `force: rebased`.
- `Repo` (`orchestrator/repo.dart`): `fetch`, `remoteBranchExists`, `isAncestor`, `commitsSince`, `commit`, `push(branch, {force})` (`--force-with-lease`). No merge/switch wrappers; callers use `repo.git.out([...])`.
- Commands dispatch in `run(argv)` in `tool/agentctl/lib/agentctl.dart` (`switch (command)`, `usage` string); `runChainCommand(ws, topic, chain)` in `orchestrator/entry.dart`; `featureStart`, `publishPlan`, `rollback`, `featureFinish` in `orchestrator/feature.dart` take `Workspace` and `GitHub` (no DI container).
- `setFrontmatterStatus(doc, status)` in `tool/agentctl/lib/src/commands/spec_docs.dart` only rewrites an existing key; `newSpec` renders `docs/_templates/spec_requirements.md` with `renderTemplate` (placeholders `title, topic, date, owner, version, issue`).
- `docs_check.dart`: `_topFolders` allowlist; duplicate note names are only reported outside `docs/specs/`; `[[a/b]]` matches any path ending in `/a/b` — always link spec notes with the full `specs/<topic>/notes/<name>` path.
- Test fixtures: `Fixture.create()` and `stepFile(...)` in `tool/agentctl/test/_fixture.dart`; `chainFixture()` etc. — see [[specs/orchestrator_v3/notes/chain_run|ChainRun]].
- `progress` (`spec_docs.dart`) still queries `gh pr view feat/$topic` (slash) — a stale branch name; not fixed here.

### GitHub

- Board: user project **Smriti** #8 (`PVT_kwHOAiBzQs4BVSX2`), private. Status options today: Backlog, Ready, In progress, In review, Done (no Draft). Also single-selects Priority (P0–P2) and Size (XS–XL), number Estimate, dates Start date / Target date, and a built-in Milestone field. #181 (this feature) is in Backlog.
- The `gh` token now has `read:project,project`. The repo has no milestones yet.
- Repo `Shakleen/smriti-frontend`; features branch from and merge into `dev`; CI only runs on PRs into `main`.

### Fuzz targets

- `kiri_check` 1.3.1 depends on `test ^1.25.2` (already transitive in `pubspec.lock`); `property(...)` registers one `test`; `forAll(arbitrary, block, {maxExamples, seed, edgeCasePolicy, ...})`.
- No property library today; hand-rolled seeded fuzzing exists in `packages/flash_card/test/src/scheduler/fsrs_scheduler_test.dart` (group `FsrsScheduler fuzzing`, `Mulberry32Random(seed)`).
- `test_support` depends on `core` → `core` can't dev-depend on `test_support` (hence [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]]).
- `formatSteps(parseSteps('0.5s'))` = `'0s'`, which `parseSteps` rejects: `_formatStep` falls back to `${ms ~/ 1000}s` (`packages/feature_deck/lib/src/presentation/bloc/deck_options_bloc/inputs.dart`). Callers: `deck_options_bloc/states.dart`, `load_handlers.dart`, the two step inputs' validators; tests in `test/presentation/bloc/deck_options_bloc/inputs_test.dart` (groups `parseSteps`, `formatSteps`).
- `comparisonKey` (`packages/core/lib/src/domain/sanitization/comparison_key.dart`): lower-case, collapse whitespace, trim, strip `[.,;:!?।]+$`, trim — one pass, so `'a. .'` → `'a.'`. No test for it in `core`.
- flash_card JSON converters (`lib/src/database/converters/json_converters.dart`, not exported): `StringListConverter`, `DoubleListConverter`, `DurationListConverter` (int ms), `EasyDayListConverter` (`.name`), `JsonMapConverter`. `UtcDateTimeConverter` stores `toUtc().toIso8601String()` (microseconds). `VariantContent.fromRow(type, json)` never throws; `toJson()`. `FsrsCard` asserts `(step == null) == (state == CardState.review)`.
- FSRS constants (`scheduler/fsrs_constants.dart`): `stabilityMin = 0.001`, `minDifficulty = 1`, `maxDifficulty = 10`. `retrievability` returns 0 for a never-reviewed card; non-UTC times throw.
- `LoadBalancer.findInterval(interval, lower, upper)` returns `int?` (null above `maxLoadBalanceInterval`). `cappedDueCount({newAvailable, reviewAvailable, newDoneToday, reviewDoneToday, newLimit, reviewLimit})` in `database/capped_due_count.dart` (not exported).
- FTS: `search_index` uses `tokenize = 'trigram'`; `SearchDao.search` takes the LIKE-prefix path under 3 characters, else a quoted-phrase MATCH. DAO tests build `AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()), const Logger(level: LevelEnum.off))` (see `search_dao_test.dart` `insertDeck` / `insertCard` helpers).
- `CardDao.insertCard(...)` and `NoteDao.insertNote(...)` return `Either<StorageException, Unit>` — no id; read back by selecting the single row, then `fetchCard(id)` / `fetchVariants` / `fetchNote(id)`.
- Repositories never catch: DAOs catch `on Exception` into `Left(StorageException…)`; repositories `mapLeft(_mapStorage)` → `Failure.storage()`. `DeckOptionsRepository` maps specific causes first (`_mapDeleteFailure`, `_mapNameFailure`, …). `StorageException` (in `core/lib/src/errors/storage_exception.dart`) has `readFailure`, `writeFailure`, `deleteFailure`, `encryptionFailure`.
- `feature_auth` mappers are extensions in `lib/src/data/models/mappers/auth_mappers.dart`: `SignInCredentials.toDto()`, `SignUpCredentials.toDto()`, `SignInResponseDto.toEntity()` → `AuthTokens`.
- Versions: `test_support` 1.0.2, `core` 1.0.1, `flash_card` 0.15.4, `feature_deck` 0.53.1, `feature_card` 0.5.0, `feature_note` 0.5.0, `feature_auth` 0.3.1. `flash_card` has no `mocktail`; `core`, `feature_*` do.

## Goals

| Goal | Chain | Steps | What is green at the end |
| --- | --- | --- | --- |
| G1 | 01 | 01-01 – 01-03 | runner key, briefs with notes and full examples, identifier rule; agentctl-test |
| G2 | 01 | 01-04 – 01-08 | characterize mode and run, planner docs, fuzz_support skeleton, chains 05-06 unstaged; agentctl-test, docs-check, plan-check |
| G3 | 02 | 02-01 – 02-03 | GitHub PR model, stacked preflight, restack core; agentctl-test |
| G4 | 02 | 02-04 – 02-06 | hand-fix propagation, feature-run and restack commands, workflow docs; agentctl-test, docs-check |
| G5 | 03 | 03-01 – 03-03 | config, milestone and dependency API, board; agentctl-test |
| G6 | 03 | 03-04 – 03-07 | milestone note, publish-milestone, milestones folder, plan-milestone skill; agentctl-test, docs-check |
| G7 | 04 | 04-01 – 04-03 | feature-start gating and prefill, publish-plan board and estimates; agentctl-test |
| G8 | 04 | 04-04 – 04-07 | chain board transitions, actuals, feature-finish, estimates command, docs; agentctl-test, docs-check |
| G9 | 05 | 05-01 – 05-03 | fuzzProperty, learning-steps codec, core sanitizers; whole workspace |
| G10 | 05 | 05-04 – 05-05 | flash_card round trips and scheduler invariants; whole workspace |
| G11 | 06 | 06-01 – 06-02 | search, browse, card and note DAO properties; whole workspace |
| G12 | 06 | 06-03 – 06-04 | repository failure mapping, auth mappers; whole workspace |

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-planner_and_briefs` | human: runner key, linked notes in briefs, identifier rule, characterize, planner docs, fuzz_support skeleton | tool/agentctl |
| 02 | `chains/02-stacked_chains` | human: stacked chain PRs, restack, feature-run | tool/agentctl |
| 03 | `chains/03-milestones` | human: config, board, milestone note, publish-milestone, plan-milestone skill | tool/agentctl |
| 04 | `chains/04-board_lifecycle` | human: board and milestone through feature-start → finish, estimates and actuals | tool/agentctl |
| 05 | `chains/05-fuzz_pure` | agent: fuzzProperty, codec fix, sanitizers, flash_card round trips and invariants | fuzz_support, feature_deck, core, flash_card |
| 06 | `chains/06-fuzz_data` | agent: DAO, repository and mapper properties | flash_card, feature_card, feature_deck, feature_note, feature_auth |

**01 — planner and briefs** (human)
- 01-01 `runner: human` key: plan-check and run-chain refusal
- 01-02 briefs inline linked notes and whole acceptance examples
- 01-03 plan-check repeated-identifier rule
- 01-04 `tdd: characterize` verdict; property cases visible to the check gate
- 01-05 characterize steps in the chain run
- 01-06 planner, critic and vault docs adopt linked notes
- 01-07 property-testing rules in testing, planner, critic and test-writer docs
- 01-08 scaffold fuzz_support and unstage chains 05–06

**02 — stacked chains** (human)
- 02-01 PR model, retarget, shared FakeGitHub, `Repo.merge`
- 02-02 stacked preflight
- 02-03 restack: merged, squashed, closed, out-of-order lower chains
- 02-04 restack: hand fixes and conflicts; preflight uses restack
- 02-05 `feature-run` and `restack` commands
- 02-06 workflow docs for stacking

**03 — milestones** (human)
- 03-01 `AgentctlConfig` and `config.yaml`
- 03-02 GitHub milestones, issue details and blocked-by links
- 03-03 Smriti board
- 03-04 milestone note parser, cycles, sizes and schedule
- 03-05 `publish-milestone`
- 03-06 `milestones/` vault folder and template
- 03-07 `/plan-milestone` skill and docs

**04 — board lifecycle** (human)
- 04-01 feature-start refuses open blockers
- 04-02 feature-start milestone, brief, estimate and Draft
- 04-03 publish-plan: Ready, milestone, chain order, planned estimate
- 04-04 chain run: milestone, In progress, In review
- 04-05 actuals and drift report
- 04-06 feature-finish Done and `agentctl estimates`
- 04-07 lifecycle docs and estimates base

**05 — fuzz pure** (agent)
- 05-01 `fuzzProperty`
- 05-02 learning-steps codec to domain, round trip fixed
- 05-03 core sanitizers and `comparisonKey` idempotent
- 05-04 flash_card JSON round trips
- 05-05 FSRS, load balancer and capped due count invariants

**06 — fuzz data** (agent)
- 06-01 search and browse DAOs never throw and find substrings
- 06-02 card and note DAO round trips
- 06-03 repositories map any storage failure
- 06-04 auth mappers preserve fields

## Feature-wide rules

- Test-first in every chain, including the human ones: write a step's listed cases, see them fail, then implement.
- Every property uses `fuzzProperty` defaults unless the step says otherwise; never `Random()` without a seed in a test.
- No step edits `docs/specs/improve_identification/`.
