---
tags:
  - spec
topic: orchestrator_v3
---
# Orchestrator v3 — plan

Requirement: [[specs/orchestrator_v3/requirements|requirements]]. Workflow: [[planning]]. Design hub: [[agentic_workflow]].

Four workflow upgrades: [[specs/orchestrator_v3/notes/linked_notes|linked notes]] that agents also receive, [[specs/orchestrator_v3/notes/stacking|stacked chains]], milestones with the [[specs/orchestrator_v3/notes/board|Smriti board]] and [[specs/orchestrator_v3/notes/estimates|estimates]], and property tests through [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

> [!important] Chains 01–04 are [[specs/orchestrator_v3/notes/human_chain|human chains]]
> They change `tool/`, `.claude/`, `docs/`, `justfile` and the root `pubspec.yaml`, which agents can never write. You run them in an interactive session, step by step, tests first. Chains 05–06 run through `agentctl` with `just feature-run TOPIC=orchestrator_v3` — the first stacked run.

> [!warning] Before chain 05
> After chain 01 merges, `git pull --ff-only` on `feat-orchestrator_v3` and re-run `just publish-plan TOPIC=orchestrator_v3` to create the chain 05–06 sub-issues. Add the **Draft** option to the Smriti board's Status field — from 03-01 on, `config.yaml` turns the board on and every preflight checks it.

## Decisions

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Execution | Hybrid: chains 01–04 are [[specs/orchestrator_v3/notes/human_chain\|human chains]] (`runner: human`) done by you in interactive sessions; chains 05–06 run through `agentctl`. Agents never get write access to `tool/`, `.claude/`, `docs/`, `justfile`. |
| D2 | `runner: human` | New optional step key, values `agent` (default) \| `human`. plan-check rejects any other value and a chain that mixes runners (A8); `run-chain` refuses a human chain before touching git or GitHub (A7); `feature-run` stops at an unfinished human chain. |
| D3 | Spec notes | `docs/specs/<topic>/notes/<snake>.md` with `tags: [spec-note]`, `topic`, `kind`; linked path-qualified on first mention per file. Notes replace per-entity bullets in **Facts found while planning**. See [[specs/orchestrator_v3/notes/linked_notes\|linked notes]]. |
| D4 | Repeated-identifier rule | plan-check error: a backticked PascalCase identifier (≥ 2 humps, exact backtick content) in the bodies of ≥ 3 of requirements.md, plan.md and step files needs `notes/<snake_case>.md` and ≥ 1 link to it from those files. Frontmatter and notes don't count; a spec without a `notes/` folder is exempt, so `improve_identification` stays valid (A1–A3). *(planner: the ≥ 2-humps filter and snake mapping)* |
| D5 | Briefs inline notes | `stepContext` adds a `Linked notes` section: each distinct `[[specs/<topic>/notes/…]]` target in the step file, body without frontmatter, first-appearance order, depth 1; other links not inlined (A4, A5). |
| D6 | Acceptance lines | Briefs and the chain issue take an example's continuation lines up to the next list item, heading or blank line (A6). One shared function serves `briefs.dart` and `feature.dart`'s `_acceptanceFor`. |
| D7 | Planner updates | `/plan-feature`, `plan-critic`, [[planning]] and [[documentation]] adopt linked notes; `plan-critic` also checks for missing or unlinked notes and missing property cases; `docs/bases/notes.base` lists spec notes. |
| D8 | Stacking | Chain NN+1 needs chain NN's PR ready (open, not draft) or merged; branches from and targets `feat-<t>--NN` while NN is unmerged (A9, A10). See [[specs/orchestrator_v3/notes/stacking\|stacking]]. |
| D9 | Merge commits | Chain PRs merge with a merge commit, bottom-up. Restack merges and fast-forward pushes only; the preflight rebase and its force push are removed. Squash, closed-unmerged and out-of-order merges halt (A11–A13, A17). The feature PR into `dev` may still squash. |
| D10 | Restack triggers | Every chain preflight, and `just restack TOPIC=`. Hand fixes on a lower chain are merged upward at the next chain boundary; a chain that has already started gets no merge into its own branch until it's done (a mid-step merge would pollute the step's diff), only its PR retarget; a conflict aborts, pushes nothing, halts (A14). Preflight accepts any clean `feat-<t>--NN` branch as its starting point. *(planner: mid-run deferral)* |
| D11 | `feature-run` | `just feature-run TOPIC=` runs, in order, every chain whose PR is not ready or merged, stopping at the first non-zero exit; `just feature-run` re-runs it while it exits 75 (agentctl changed), at most 10 times (A15, A16). *(planner: restart handling)* |
| D12 | Review comments | Agents never act on PR review comments; you fix by hand with `Agent-Phase: human`. |
| D13 | Chain sub-issue order | `publish-plan` marks each chain sub-issue blocked by the previous one; idempotent; never read back (A41). |
| D14 | Board | The existing **Smriti** user project (#8). Items are feature issues. Status options Backlog, Draft, Ready, In progress, In review, Done; you add `Draft` by hand once; every board-writing command checks the options before its first write (A23). See [[specs/orchestrator_v3/notes/board\|board]]. |
| D15 | Config | `tool/agentctl/config.yaml` holds the board (owner, number, field and status names) and `steps_per_day: 10`. No file → no board writes. See [[specs/orchestrator_v3/notes/agentctl_config\|config]]. *(planner: file location and shape)* |
| D16 | Transitions | Backlog (new item from `publish-milestone`) → Draft (`feature-start`) → Ready (`publish-plan`) → In progress (chain preflight) → In review (wrap-up when every chain is ready or merged) → Done (`feature-finish`). A halt changes nothing (A25–A30). |
| D17 | Milestone planner | New interactive skill `/plan-milestone <slug>` (Opus) writes `docs/milestones/<slug>.md` in the main checkout on `dev`; `just publish-milestone SLUG=` commits it straight to `dev`, pushes, then creates or updates the GitHub milestone, feature issues, dependencies and board fields (A18–A22, A50). See [[specs/orchestrator_v3/notes/milestone_note\|milestone note]]. |
| D18 | Publish idempotence | Milestone matched by title; a feature by its `issue:` or by exact issue title within the milestone. Never deletes or closes; a feature dropped from the note is reported (A19, A20). Items already on the board keep their Status. |
| D19 | Feature dependencies | `depends_on` → GitHub native "blocked by" links. `feature-start` refuses while a blocker is open; `FORCE=1` proceeds and records it in the metadata table; cycles fail before any GitHub call; cross-milestone blockers allowed as `'#<n>'` (A21, A22, A24). |
| D20 | Milestone propagation | `feature-start` reads the issue's milestone and brief (Overview, `**Milestone**` row); `publish-plan` sets the milestone on the feature PR and chain sub-issues; preflight on each chain PR (A25–A28). |
| D21 | Estimates | Priority P0–P2 and a step range per feature; Size and days from the upper bound and `steps_per_day`; sequential calendar-day schedule from `start:`; milestone due = latest target (A42, A43). See [[specs/orchestrator_v3/notes/estimates\|estimates]]. |
| D22 | Re-estimate and actuals | `publish-plan` writes `planned_steps` (agent steps only — human chains have no measured actuals) / `planned_days` and the board Estimate; the In-review wrap-up writes `actual_days` / `steps_per_day_actual` and comments the drift on the feature issue (A44, A45). *(planner: start = earliest `Agent-Phase: start` commit; Target date recompute)* |
| D23 | Estimate tracking | Numbers live in each requirements.md's frontmatter (no shared log to conflict); `docs/bases/estimates.base` shows them; `agentctl estimates` recommends the median once ≥ 3 features are finished (A46). |
| D24 | Chain dependencies | No `depends_on` between chains: chain order already is the dependency, enforced by preflight. |
| D25 | `tdd: characterize` | New mode for tests that pin existing behaviour: red needs every case to pass, no stubs, no `lib/` change (the step's `pubspec.yaml` bullets are applied in red); no green; the test-writer gets no red self-check and a failing case halts with its output even when it reports done (A47–A49). The check gate learns to see `fuzzProperty` cases. See [[specs/orchestrator_v3/notes/characterize\|characterize]]. |
| D26 | Fuzz library | `kiri_check` 1.3.x behind `packages/fuzz_support`: `fuzzProperty` with fixed `fuzzSeed = 20260930`, `fuzzRuns = 100`, `shrink: false` for async bodies; `fuzzText()` generates BMP text without lone surrogates; database properties use `runs: 50`. Depends only on `flutter_test` + `kiri_check`, so `core` can use it (A31). *(planner: seed value, DB run count, and **no** re-export from `test_support` — kiri_check's top-level names would clash)* |
| D27 | Learning-steps codec | `parseSteps` / `formatSteps` move to `packages/feature_deck/lib/src/domain/codecs/learning_steps_codec.dart`; `_formatStep` writes exact decimal seconds by integer arithmetic (`500 ms` → `0.5s`, `1234 ms` → `1.234s`) (A32). |
| D28 | Fuzz targets | A32–A40 as in the requirements; A39 reworded: a DAO `Left(StorageException)` of any cause maps to `Left(Failure)`, never a throw. |
| D29 | `comparisonKey` fix | `comparisonKey('a. .')` is `'a.'` but `comparisonKey('a.')` is `'a'` — not idempotent. The trailing pattern becomes `[.,;:!?।\s]+$` so trailing punctuation and spaces strip together (A36, A51). *(planner — found while planning; audit)* |
| D30 | Where tests go | agentctl tests in `tool/agentctl/test/`; human chains end each goal with `just agentctl-test`, `just docs-check`, `just plan-check TOPIC=orchestrator_v3`. |
| D31 | Staging | Chains 05–06 waited in `staged/` until step 01-08 moved them into `chains/`; `publish-plan` is re-run after chain 01 merges. *(planner)* |
| D32 | Versions | `tool/agentctl` `version:` bumps once per human chain (first step); each package once per chain, in that chain's first step touching it. |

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
