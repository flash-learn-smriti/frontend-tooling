---
tags:
  - milestone
slug: orchestrator_v5
title: "Orchestrator v5: maintainable agentctl"
start: 2026-10-08
features:
  - topic: agentctl_data_layer
    title: Repositories for agentctl's outside world
    priority: P0
    steps: [56, 56]
    depends_on: ['#259']
    brief: |
      The process-facing half of the data layer (split during planning; the filesystem and
      the state DTOs are `agentctl_files_and_dtos`). git, the `gh` CLI, the board, the
      `claude` CLI, the gate sandbox (`run.sh`), process control and the clock go behind
      domain interfaces whose `data/` adapters return `Either<Failure, T>`, registered in the
      container with a run scope for runtime values; gh responses and the claude stream are
      parsed into freezed DTOs mapped to freezed entities. Every caller, `run_chain.dart`
      included, folds the `Either` with `orThrow()`, and `Failure` carries today's exact error
      texts, so halt reports and gate JSON don't change. `ChainRun` gets its collaborators
      injected; a structure-test rule allows adapter construction only in `data/`, `core/di/`
      and the two entry points. One shared `test/support/` holds the fakes
      (`extends Fake implements …`) and one mocktail `Mock` per interface. Takes
      `orchestrator/claude.dart`, `orchestrator/repo.dart` and `orchestrator/github.dart` off
      the 400-line allowlist. Pure refactor except that a claude launch that cannot start halts
      the unit instead of reporting a crash. Planned at 56 steps in seven agent chains
      (`docs/specs/agentctl_repo/`). Leaves the `GitHub`/`Board` typedefs and eight raw
      `ws.git` call sites to `agentctl_commands`.
  - topic: agentctl_files_and_dtos
    title: Filesystem seam and typed state for agentctl
    priority: P0
    steps: [25, 35]
    depends_on: [agentctl_data_layer]
    brief: |
      The second half of the data layer, split off `agentctl_data_layer` during planning.
      Every `File`/`Directory`/`FileSystemEntity` site in `tool/agentctl/lib` (about 150 in
      30 files) goes behind a `FileStore` domain interface (read, write, writeAtomic, append,
      exists, list, delete) with an `Either`-returning `data/` adapter, migrated file by file;
      the claude transcript writes too. The remaining `DateTime.now()` calls (ledger, state
      files, locks, tracking, feature, deps, the entry points) move onto `Clock`. Freezed DTOs
      replace the hand-read JSON and YAML: ledger rows as a sealed union with one case per
      kind (all 19), `toJson` in today's key order with `ts` first; `InProgress`,
      `HaltRecord`, the status and lock files; and `config.yaml` (`AgentctlConfig`,
      `BoardConfig`, `Budgets`, `LadderConfig`, `forbid_global`) with today's validation
      errors word for word, taking `config.dart` off the 400-line allowlist. Pure refactor:
      every file agentctl writes is byte for byte the same. Leaves out `ReviewState` and
      `Finding` (`agentctl_chain_run_split`) and `Platform.environment` (`agentctl_commands`).
  - topic: agentctl_chain_run_split
    title: Break up the chain runner
    priority: P0
    steps: [30, 45]
    depends_on: [agentctl_files_and_dtos]
    brief: |
      Splits the `ChainRun` god class (`orchestrator/run_chain.dart`, about 3.8k lines) along
      its real responsibilities: a step pipeline that runs a list of `Phase` strategies (red,
      green, snap, polish, check), the escalation ladder (`climb`, attempts, arbitration,
      diagnosis), the review pipeline (reviewers, skeptic, fix, defer), the gate runner that
      the phases call, commit and trailer writing, and GitHub reporting (sync, halt report,
      wrap-up). Each collaborator is a class with a narrow interface; adding a phase or role
      means a new file plus one registration. Everything lands under `chain/` in the
      foundation's layout; `Step`, `Finding`, `ReviewState`, `LadderResult` and run state
      become freezed, and collaborators are injected. Every step is `tdd: refactor`: one
      collaborator out per step, at most three `lib/` files, and the matching slice of
      `run_chain_test.dart` moved to a test file named for the collaborator with its
      assertions unchanged. Ends with `run_chain.dart` deleted or under 400 lines and off the
      allowlist. Pure refactor; leaves out new behaviour, the gate commands and the test
      pyramid.
  - topic: agentctl_commands
    title: Commands, gates and the oversized files in place
    issue: 262
    priority: P1
    steps: [50, 55]
    depends_on: [agentctl_chain_run_split]
    brief: |
      Moves the hand-rolled dispatch in `lib/agentctl.dart` onto `package:args`
      `CommandRunner`: one `AgentctlCommand` class per subcommand in its area's
      `presentation/commands/`, resolved from the container, so a new command is a new
      file. Every verdict command extends `GateCommand`, which owns the report file, the one
      JSON line and the exit code; `GateResult` is freezed with today's JSON. Gates still run
      sandboxed as subprocesses: the chain asks for them through a typed `GateCall` whose
      `toArgs()` is today's argv. Splits the six oversized files by responsibility into their
      areas (`orchestrator_gates.dart` into `gates/`, `briefs.dart` into `plan/domain` and
      `agents/domain`, `plan_check.dart` into `plan/`, `feature.dart` into a new `feature`
      area, `entry.dart` down to the run-chain composition) and deletes the 400-line
      allowlist. The CLI is pinned through the real binary first; command names, flags, JSON
      and exit codes stay, except that an unknown flag is now an error and the usage text is
      generated. Needs a `check` change on `dev` first (import-only edits outside `files:`
      don't count). Planned at 55 steps in nine agent chains
      (`docs/specs/agentctl_commands/`). Leaves the other legacy modules to
      `agentctl_modules`.
  - topic: agentctl_modules
    title: The remaining legacy modules in their areas
    priority: P2
    steps: [45, 60]
    depends_on: [agentctl_commands]
    brief: |
      Moves the ~40 legacy modules `agentctl_commands` leaves (`lib/src/*.dart`,
      `commands/`, `orchestrator/`) into their areas' layers in dependency order, breaking
      the cycles that keep `paths`, `supervisor`, `gate_override`, `trailers` and `roles` out
      of a domain layer (`chain/domain` already imports them). Deletes the re-export barrels
      (`config.dart`, `shell.dart`, `git.dart`, `orchestrator/claude.dart`, `board.dart`,
      `github.dart`), which hide `data/` imports from the boundary check, and the
      `GitHub`/`Board` typedefs; gives the raw `ws.git` calls in `gate_cache`, `spec`,
      `trusted_root`, `native_assets`, `deps`, `docs_check`, `entry` and `Workspace.discover`
      methods on `GitRepositoryInterface`; drops the remaining `const` system-adapter defaults
      and the `Platform.environment` reads; moves `result.dart` (`GateError` and `GateResult`
      into `core/`) and `entry.dart`'s composition; and removes `legacyFolders`, so the
      placement rule rejects any file outside `core/` and the areas. Uses the import-only
      `check` rule `agentctl_commands` added. Pure refactor: every test keeps its name and
      assertions.
  - topic: declared_dependencies
    title: Dependencies and version bumps by the orchestrator only
    priority: P1
    steps: [10, 18]
    depends_on: [agentctl_commands]
    brief: |
      Today an agent edits a package `pubspec.yaml` to add a dependency or bump the version,
      and the post-edit hook resolves it through `agentctl deps`. After this, no agent writes
      any `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`: the pre-edit hook denies
      every role, the `check` gate halts on one in the agents' diff like a protected path,
      the pre-bash deny for `pub add` names the new way, and the hook's pubspec branch is
      removed. A step declares its dependency changes in its frontmatter: `deps:` with `add:`
      and `remove:` lists of `<package>: <constraint>`, a `dev:` prefix for a dev dependency,
      a bare workspace package name allowed, nothing else (`plan-check` rejects path, git or
      hosted sources, overrides and a non-pub.dev name; a `characterize` step in a package
      without `fuzz_support` must add it). Versions are the plan's too: the first step of a
      chain that touches a package carries `version: <new>` for that package (the app's
      form is `major.minor.patch+build`, and the build number must grow as well), and
      `plan.md` lists every one in a Versions table (`| Package | From | To | Step |`) that
      `/plan-feature` writes with the patch, minor or major choice the code style guide
      asks for. `plan-check` rejects a chain whose first step on a package lacks `version:`,
      a later step of the same chain that repeats it, a version not greater than the
      previous chain's (the current pubspec for chain 01, so the plan's versions rise
      chain by chain), a malformed one, and a table that disagrees with the steps. A new
      `deps` phase runs before red as the step's first phase, on a new `Phase` file plus one
      registration: the orchestrator runs `flutter pub add` or `dart pub add` (by whether
      the package depends on the Flutter SDK) with `--dev` where asked, `pub remove` for
      removals, writes the step's `version:` into the pubspec, resolves through
      `agentctl deps` as today, and commits the result with an `Agent-Phase: deps` trailer,
      so a resume reads it from the trailers and a step with neither `deps:` nor `version:`
      writes no commit. The implementer and test-writer prompts lose their version-bump and
      dev-dependency instructions; the quality reviewer stops judging bumps. A dependency
      the step does not declare is a plan defect: the agent disputes it, and the arbiter
      rules on the spec as for any dispute. Applies to `tool/agentctl/pubspec.yaml` under
      self-hosting too, retiring the pubspec hook branch `agentctl_self_hosting` extended,
      and to human steps, which carry `version:` and `deps:` the same way. Leaves out
      changing an existing constraint.
  - topic: dependency_upgrades
    title: Upgrade or loosen a constraint from the plan
    priority: P2
    steps: [8, 14]
    depends_on: [declared_dependencies]
    brief: |
      `deps:` gains a third list, `upgrade:`, of `<package>: <constraint>` entries for a
      package the step's pubspec already lists in `dependencies` or `dev_dependencies`;
      tightening, loosening and raising a constraint are all this one list. `plan-check`
      rejects an entry whose package is absent, whose constraint equals the current one, that
      names a non-pub.dev source, or that also appears in `add:` or `remove:` of the same
      step. The `deps` phase applies it with `dart pub add` or `flutter pub add`
      `<package>:<constraint>` (which rewrites the constraint in place), resolves through
      `agentctl deps`, and commits it in the step's `Agent-Phase: deps` commit. The
      workspace resolves as one, so a constraint another package pins can make the upgrade
      unresolvable: that halts the step before red as a plan defect, never an infra retry,
      with pub's output and the conflicting package named in the halt report. Leaves out a
      workspace-wide `pub upgrade` or major-version sweep: one package and one constraint per
      entry, like every other `deps:` change.
  - topic: agentctl_test_pyramid
    title: Fast unit tests for agentctl
    priority: P1
    steps: [20, 35]
    depends_on: [agentctl_commands]
    brief: |
      The agentctl suite takes about 6 minutes (872 tests, almost all end to end through
      `ChainRun`) and every self-hosted chain pays that at each chain gate. With the seams
      from the refactor in place, adds unit tests per collaborator (phases, ladder, review
      pipeline, gate runner, reporting, commands) on the shared fakes, then cuts the
      end-to-end layer down to a few smoke tests per flow (happy path, halt and resume,
      review fix). The first chain adds a line-coverage report for `tool/agentctl/lib` to the
      agentctl gate (lcov from `dart test --coverage`) and records the value at the feature's
      start in the spec; the chain gate fails if it drops below that. Under the trust rule
      that gate code runs only from the next feature on, so inside this feature the number
      is in each chain PR for the human to compare, and the floor is enforced by the
      orchestrator from `linked_plan_notes` onward. Every end-to-end case
      removed is named in the step that removes it next to the unit case that now pins the
      same behaviour (`tdd: none` for the deletions, `tdd: strict` for the unit tests).
      Target: the full suite under 60 seconds on the dev machine. Leaves out the Flutter
      app's tests.
  - topic: linked_plan_notes
    title: Behaviours and decisions as linked notes
    priority: P1
    steps: [15, 25]
    depends_on: [agentctl_commands]
    brief: |
      Today behaviours (`A1`) and decisions (`D2`) are written in `requirements.md` and
      `plan.md` and their text is copied into step files and briefs. This extends the
      existing spec notes (`docs/specs/<topic>/notes/`, kinds entity, component, rule, term,
      already inlined into briefs) with two kinds, `behaviour` and `decision`, each a note
      with `id: A1` or `id: D2` in its frontmatter, referenced everywhere else by wikilink
      only. A step's `decisions: [D22]` keeps its ids but `plan-check` resolves them to notes
      instead of table rows; `plan.md`'s Decisions section becomes a list of links, and the
      acceptance examples in `requirements.md` the same. `plan-check` rejects a dangling id
      or link, and rejects copied text: any line of a note's body of 40 or more characters
      that appears verbatim in `requirements.md`, `plan.md` or a step file. The brief
      builder resolves the linked notes and inlines their text as it does today, so an agent
      still gets everything in one read. Two chains: chain 01 is `runner: human` for the
      protected files, the `behaviour` and `decision` templates under `docs/_templates/` and
      the `/plan-feature` skill under `.claude/`; chain 02 is the agentctl side. Existing
      finished specs are left as they are; the old format keeps working for in-flight
      features (`custom_themes`). Leaves out rewriting the workflow docs and migrating the
      finished specs.
  - topic: spec_notes_migration
    title: Migrate finished specs into linked notes
    priority: P2
    steps: [10, 18]
    depends_on: [linked_plan_notes]
    brief: |
      Adds `agentctl migrate-notes <topic>`, a command that converts one old-format spec in
      place: every `- **A<n>** —` line of `requirements.md` becomes a `behaviour` note and
      every `D<n>` row of `plan.md`'s Decisions table a `decision` note under
      `docs/specs/<topic>/notes/`, with `id:` in the frontmatter and the original text as the
      body; the lines and rows are replaced by wikilinks; a step file's `decisions:` ids stay
      and now resolve to the notes; a sentence copied verbatim into a step file or brief is
      replaced by the link; and the command ends by running `plan-check` on the result. It is
      idempotent, prints every file it changed, and refuses a spec whose feature PR into
      `dev` is not merged (asked of `gh`) unless told `--force`; the Status cell and
      `actual_days` are not trusted, since finished specs still read "In progress" today.
      Two chains: chain 01 is the command, an agent chain in `tool/agentctl`; chain 02 is
      `runner: human` and runs it on every finished spec (`settings_shell`,
      `orchestrator_v3`, `general_settings` and whatever else has finished by then),
      committing `docs/` with `just docs-check` clean. `feature-finish` runs it on an
      old-format spec from then on, so `custom_themes` migrates when it finishes. Leaves out
      `orchestrator_v4`, which is an audit folder, not a spec.
  - topic: plan_amendment
    title: Amend the plan when the spec is wrong
    priority: P1
    steps: [10, 18]
    depends_on: [linked_plan_notes]
    brief: |
      Today, when the arbiter rules a test dispute `spec_wrong`, the chain opens a
      spec-defect issue and halts for a human. Instead, a new `plan-amender` role (Opus,
      medium effort, prompt under `tool/agentctl/prompts/`) gets the dispute, the ruling, the
      step file and its linked notes, and returns a minimal edit to the disputed step file's
      Goal, Do, Don't, `tests:` cases and `deps:` (the only other frontmatter key it may
      touch, so a missing dependency is amendable), and only if needed to later steps of the
      same chain. It runs only on that ruling, never otherwise. Agents still cannot write
      `docs/`: the orchestrator applies the returned edit, re-runs `plan-check`, commits it
      with an `Agent-Phase: amend` trailer, then continues exactly as a `test_wrong` ruling
      does: a
      `red-fix` run by the test-writer corrects the tests to the amended step (which
      re-snapshots them for the drift checks), and green resumes with the ruling and the
      amendment as its instructions. The spec-defect issue is still opened, labelled
      `amended` and linking the commit, so a human reviews the change in the PR. Limits, each
      halting exactly as today: one amendment per step; an edit that touches
      `requirements.md`, a note, or a step's `stubs:`, `files:` or `packages:`; a failed
      `plan-check`; or more than 40 changed lines across the edited step files. Leaves out a
      proactive challenge of plans that are not blocked.
  - topic: agentctl_docs
    title: Current, linked workflow docs
    priority: P2
    steps: [8, 15]
    depends_on:
      - '#258'
      - agentctl_modules
      - declared_dependencies
      - dependency_upgrades
      - agentctl_test_pyramid
      - linked_plan_notes
      - spec_notes_migration
      - plan_amendment
    brief: |
      Rewrites `docs/workflow/*` and `docs/guides/planning.md` to describe the orchestrator
      as it now is: one note per concept (phase, role, gate, ladder, review, amendment, self
      hosting, `tdd: refactor`, declared dependencies, the code architecture), each fact
      stated once and linked from everywhere else, outdated passages removed (the "agents
      can never write `tool/`" rule, pubspec edits resolving on save, the hand-rolled
      dispatch, `_fake_github.dart`), and `tool/agentctl/AGENTS.md` pointing into it.
      `just docs-check` clean. Entirely `runner: human`, since `docs/` stays protected
      under the flag. Leaves out the app's own guides.
---
# Orchestrator v5: maintainable agentctl

## Goal

Make `agentctl` easy to maintain, extend and change without changing what it does: the app's
project structure (areas split into `domain`, `data` and `presentation`, enforced by the
boundary check), its toolkit (`get_it`/`injectable`, `freezed`, `fpdart`, `mocktail`), SOLID
seams, small classes and files, fast unit tests, and docs that state each fact once and link it.
Three capabilities are new: agentctl chains may change agentctl itself when a feature sets
`self_hosting: true`; dependencies and versions, the app's included, are set by the plan and
written by the orchestrator, so no agent writes a pubspec; and a step whose spec the arbiter
rules wrong is amended minimally by an Opus agent instead of halting the chain.

Done means: every existing agentctl test passes with its assertions unchanged through the
refactor (features 3–6); `just lint` enforces the layer boundaries in `tool/agentctl`; the
400-line allowlist is deleted and no `lib/` file is over the cap; the `deps` phase and the plan
amender each land as new files plus one registration; the suite runs in under 60 seconds; and
the chains of `linked_plan_notes` and `plan_amendment` run to ready on the refactored
orchestrator, with commits, trailers and PR bodies of the same shape as before. Builds on
[[orchestrator_v4/README|orchestrator v4]] and [[workflow_chain_run]].

## How the refactor runs on itself

Every feature after the first is a self-hosted chain, and the trust rule decides what it runs
on: a chain executes the orchestrator from the merge-base of its feature branch with `dev`, so a
feature's own changes to agentctl are exercised only by the next feature, after a human merged
them. That is why the order below is strict: each feature is the proof of the one before it.

Three things a feature planner must get right in every plan of this milestone:

- **`tdd: refactor` is the mode for moving code** (added by `agentctl_self_hosting`). It is the
  only mode that lets a step change `lib/` and move a test file at once; `strict` needs new
  failing cases, `none` may only delete tests, `characterize` cannot touch `lib/`. The gate's
  guarantee is "every case name that existed at the step's start exists and passes at its end",
  which is what "assertions unchanged" means in the briefs.
- **Protected paths need a human chain.** Under the flag agents may write `tool/agentctl/` and
  nothing else that is protected today. A feature that also edits `justfile`, the rest of
  `tool/`, `docs/` or `.claude/` puts those edits in their own `runner: human` chain, first,
  since `plan-check` rejects a chain that mixes runners. The briefs name these chains.
- **Step size rules still hold**: one package (`tool/agentctl`), at most three hand-written
  `lib/` files, `verify:` naming test files (`dart test test/x_test.dart` in `tool/agentctl`),
  no codegen in `verify:`. Codegen for agentctl is the orchestrator's job after each agent
  phase, and once `declared_dependencies` lands, so are dependencies and versions: a step that
  needs a package says so in `deps:`, and the first step of a chain on a package carries its
  new `version:`, listed in `plan.md`'s Versions table.

## Features

### agentctl_self_hosting

The `self_hosting` flag, the merge-base trusted build, the agentctl gate (touched test files per
step, full suite per chain), `tdd: refactor`, and the sandbox, scope, gate and dependency
plumbing that must know about `tool/agentctl`. Done by hand first, because no chain can write
`tool/` yet; every later feature runs as a self-hosted chain and so exercises it.

**Done** (#258, merged in #271). Off the schedule below.

### agentctl_foundation

The app's folder layout, packages (`get_it`, `injectable`, `freezed`, `json_serializable`,
`fpdart`, `mocktail`), codegen, boundary check, structure test with the 400-line allowlist and
`tool/agentctl/AGENTS.md`. A human chain for the workspace files, then the first self-hosted
chain; moves no logic. Today the allowlist holds ten files: `agentctl.dart`,
`commands/plan_check.dart`, `commands/orchestrator_gates.dart`, `orchestrator/briefs.dart`,
`orchestrator/repo.dart`, `orchestrator/claude.dart`, `orchestrator/entry.dart`,
`orchestrator/feature.dart`, `orchestrator/github.dart` and `orchestrator/run_chain.dart`.

**Done** (#259, merged in #275; spec [[specs/app_style_structure/plan|app_style_structure]]).
Off the schedule below; the allowlist it landed holds eleven files (`config.dart` too).

### agentctl_data_layer

Domain interfaces and `data/` adapters for git, `gh`, the board, `claude`, the gate sandbox,
process control and the clock, returning `Either<Failure, T>` over freezed DTOs, registered in
the container behind a run scope, with one shared `test/support/` migrated test file by test
file. Shrinks `claude.dart`, `repo.dart` and `github.dart` off the allowlist. No behaviour change
but one (a claude launch that cannot start halts the unit). Planned at 56 steps in seven agent
chains, spec `docs/specs/agentctl_repo/` on `feat-agentctl_repo` until it merges. Its check gates run
`test/run_chain_test.dart` (about 13 minutes), so `step_gate_minutes` is 40 since 68a1435e.

### agentctl_files_and_dtos

Split off `agentctl_data_layer` while planning it: the filesystem behind a `FileStore` interface
(about 150 sites in 30 files), the remaining `DateTime.now()` calls onto `Clock`, and freezed DTOs
for ledger rows (one case per kind), state files and `config.yaml`, which takes `config.dart` off
the allowlist. Every file agentctl writes stays byte for byte the same.

### agentctl_chain_run_split

`ChainRun` split into a `Phase` pipeline, ladder, review pipeline, gate runner, commits and
GitHub reporting, one collaborator per step, each with its slice of `run_chain_test.dart`.
Takes `run_chain.dart` off the allowlist.

### agentctl_commands

`CommandRunner` with one class per command, `GateCommand` and a freezed `GateResult`, a typed
`GateCall` the chain's gate runner sends to the sandboxed gates, and the six oversized files
split into their areas. Deletes the allowlist. CLI contract unchanged but for unknown flags
and the generated usage. Planned at 55 steps (cut in two while planning: the module moves are
`agentctl_modules`); needs the import-only `check` change on `dev` before chain 01.

### agentctl_modules

Split off `agentctl_commands` while planning it: the other legacy modules into their areas,
the barrels and typedefs gone, the raw git calls, `const` adapter defaults and
`Platform.environment` reads replaced, and `legacyFolders` removed, so nothing lives outside
`core/` and the areas.

### declared_dependencies

Agents never write a pubspec again. A step's `deps:` names what to add or remove and the first
step on a package names its new `version:`, both chosen when planning and checked by
`plan-check`; a `deps` phase before red runs `pub add` or `pub remove`, writes the version and
commits with its own trailer. The first behaviour change on the refactored orchestrator, and
the proof that a new phase is one file plus one registration.

### dependency_upgrades

`deps: upgrade:` for a constraint the pubspec already has, applied by the same `deps` phase.
Small, and the first feature to extend a `deps:` list rather than add a phase.

### agentctl_test_pyramid

Unit tests per collaborator, end-to-end tests cut to a smoke layer, line coverage of
`tool/agentctl/lib` measured and held, suite from about 6 minutes to under 60 seconds.

### linked_plan_notes

Behaviours and decisions become `behaviour` and `decision` spec notes; `/plan-feature`,
`plan-check` (dangling ids, copied lines) and briefs follow. A human chain for the templates and
the skill, then the agentctl chain. Its chains run on the orchestrator as refactored by
features 2–8, the fast suite included.

### spec_notes_migration

A command that turns an old-format spec into linked notes, then a human chain that runs it on
every finished spec. In-flight specs migrate at `feature-finish`.

### plan_amendment

On a `spec_wrong` ruling, an Opus-medium `plan-amender` proposes a bounded step edit that the
orchestrator validates, commits and reports, then resumes through the existing `red-fix` path
instead of halting.

### agentctl_docs

The workflow docs rewritten against the final code, deduplicated and linked. All by hand.

## Schedule

At the configured 10 steps a day (`just estimates` reports a median of 37.5 over two finished
features, but the rule keeps 10 until three have finished), strictly in order:

| Feature | Priority | Size | Days | Start → target |
| --- | --- | --- | --- | --- |
| agentctl_data_layer | P0 | XL | 6 | 10-08 → 10-13 |
| agentctl_files_and_dtos | P0 | L | 4 | 10-14 → 10-17 |
| agentctl_chain_run_split | P0 | XL | 5 | 10-18 → 10-22 |
| agentctl_commands | P1 | XL | 6 | 10-23 → 10-28 |
| declared_dependencies | P1 | M | 2 | 10-29 → 10-30 |
| agentctl_test_pyramid | P1 | L | 4 | 10-31 → 11-03 |
| linked_plan_notes | P1 | L | 3 | 11-04 → 11-06 |
| plan_amendment | P1 | M | 2 | 11-07 → 11-08 |
| agentctl_modules | P2 | XL | 6 | 11-09 → 11-14 |
| dependency_upgrades | P2 | M | 2 | 11-15 → 11-16 |
| spec_notes_migration | P2 | M | 2 | 11-17 → 11-18 |
| agentctl_docs | P2 | M | 2 | 11-19 → 11-20 |

`agentctl_self_hosting` and `agentctl_foundation` are done and off the schedule, which restarts
on 2026-10-08. Milestone due 2026-11-20 (was 11-11: `agentctl_commands` is planned at 55
steps, three days more, and its split-off half `agentctl_modules` adds six; before that, 11-09
grew to 11-11 when the data layer was planned at 56 steps and split). The human-only feature (`agentctl_docs`)
has no `planned_steps` on the board, so its days are an estimate only.

## Out of scope

- Any change to the orchestrator's behaviour beyond the self-hosting flag, `tdd: refactor`,
  the agentctl gate, declared dependencies and upgrades, the plan amendment and the
  linked-note plan format: same phases, gates, ladder, review, commits and GitHub output.
- A chain that trusts a lower chain's agentctl: the trusted build is always the merge-base
  with `dev`.
- A proactive challenger that reviews plans that are not blocked.
- The Flutter app's tests and guides.
- Migrating `orchestrator_v4`: an audit folder, not a spec.
- Splitting agentctl into several Dart packages: one package, areas as folders.
- Replacing `Halt` with `Either` inside the chain: `Either` stops at the domain boundary.
- A workspace-wide `pub upgrade` or major-version sweep: one package, one constraint per entry.
- An automatic version bump: a version the plan does not name is never written.

## Open questions

- Whether the 40-line amendment cap and the 40-character copied-line rule are the right
  thresholds; both are single constants the specs may tune.
- Whether `agentctl_foundation`'s human chain should also bump `tool/agentctl`'s SDK
  constraint, if `injectable`'s current release needs a newer analyzer than Dart 3.13 ships.
