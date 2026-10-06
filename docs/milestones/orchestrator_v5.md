---
tags:
  - milestone
slug: orchestrator_v5
title: "Orchestrator v5: maintainable agentctl"
start: 2026-10-07
features:
  - topic: agentctl_self_hosting
    title: Let agentctl chains change agentctl
    priority: P0
    steps: [18, 28]
    depends_on: []
    brief: |
      Adds a per-feature flag, `self_hosting: true` in the spec's `requirements.md`
      frontmatter, read by `feature-start`, `plan-check` and every chain run. Under the flag a
      step may name `packages: [tool/agentctl]` and change anything under `tool/agentctl/`
      (lib, bin, test, prompts, templates, hooks, sandbox, config); the rest of `tool/`,
      `docs/`, `.claude/`, `justfile` and the workspace config stay protected and still need a
      human chain. Trust: the orchestrator, the compiled gate binary, the hooks and
      `sandbox/run.sh` that a chain executes come from the merge-base of the feature branch
      with `dev`, never from the worktree, HEAD or a lower chain's PR, so no chain ever runs
      code an agent wrote until a human merged it (`snapshotTooling`, `compileAgentctl` read
      that commit; `Repo.protectedChanges` and the restart-on-agentctl-change check exempt
      `tool/agentctl` under the flag). Plumbing the flag must open: the gate sandbox mounts
      `tool/agentctl` read-write; the step scope (`StepContext`) and the `check` gate count
      changes under it; the quick gate and the chain gate stop skipping it; the dependency
      hook resolves `tool/agentctl/pubspec.yaml` outside the sandbox like a package pubspec;
      and when the pubspec lists `build_runner`, the orchestrator runs agentctl's codegen
      outside the sandbox after each agent phase and puts the generated files in the phase
      commit (`verify:` still may not run codegen). Adds the agentctl gate: at red, green,
      polish and check only the test files the step names or touched run (`dart analyze` plus
      `dart test <files>` in `tool/agentctl`); the chain gate runs the whole suite once. Adds
      `tdd: refactor` for the move-and-split steps of this milestone: no red phase, `tests:`
      empty, `lib/` and `test/` may both change, test files may be moved or split, and the
      `check` gate requires every test case name present in the package at the step's start
      to exist and pass at its end (a snapshot taken at the step's start replaces the red
      snapshot; adding cases is allowed, deleting or renaming one halts). `plan-check` holds
      a `refactor` step to the usual size rules. Without the flag nothing changes. Built in an
      interactive session (one chain, all steps `runner: human`), since chains cannot touch
      `tool/` until it lands. Leaves out the refactor itself.
  - topic: agentctl_foundation
    title: App-style structure and packages for agentctl
    priority: P0
    steps: [12, 20]
    depends_on: [agentctl_self_hosting]
    brief: |
      Gives agentctl the app's project structure and toolkit. Layout: `lib/src/core/`
      (failures, shared utilities) plus one folder per area (`plan`, `gates`, `chain`,
      `agents`, `github`, `workspace`, `reporting`), each split into `domain/` (freezed
      entities, repository interfaces, use cases), `data/` (adapters, DTOs) and
      `presentation/` (CLI commands, rendered output). Adds `get_it` + `injectable` with one
      composition root, `freezed` + `json_serializable`, `fpdart` (`Either<Failure, T>` out of
      `data` and `domain`; `Halt` stays the chain's stop signal), `mocktail`, and
      `build_runner`, with generated files committed so the pinned trusted build compiles
      without codegen. Two chains. Chain 01 is `runner: human` because its files stay
      protected under the flag: `tool/check_import_boundaries.sh` and `just lint` extended to
      `tool/agentctl`, `just codegen` and `just agentctl-test` covering it, and the
      `pubspec.yaml` dependency additions with their first codegen run. Chain 02 is the first
      self-hosted agent chain: the composition root, `core/` failures, a structure test (layer
      and area rules apply only to files under an area folder; a 400-line cap on every `lib/`
      file with an allowlist naming today's oversized files, which later features shrink
      until `agentctl_commands` deletes the list), and `tool/agentctl/AGENTS.md` with the
      layout rules. Moves no existing logic.
  - topic: agentctl_data_layer
    title: Repositories for agentctl's outside world
    priority: P0
    steps: [25, 40]
    depends_on: [agentctl_foundation]
    brief: |
      Moves every side effect behind a domain interface with a `data/` implementation
      registered in the container: git, the `gh` CLI, the `claude` CLI, the shell, the clock,
      the filesystem and the sandbox launcher. Adapters return `Either<Failure, T>`; their
      JSON (gh responses, the claude stream, ledger rows, state files, `config.yaml`) is
      parsed into freezed DTOs and mapped to freezed entities. No class constructs its own
      dependencies any more. One shared `test/support/` of mocktail fakes replaces
      `test/_fake_github.dart`, `_recording_shell.dart` and `_flutter_shell.dart`; each step
      migrates the test files of the classes it rewires, so the fakes and their users move
      together. Steps are `tdd: refactor` (moves) or `tdd: strict` (a new adapter's own
      tests). Owns shrinking `orchestrator/claude.dart`, `orchestrator/repo.dart` and the CLI
      half of `orchestrator/github.dart` out of the 400-line allowlist. Pure refactor: CLI,
      outputs (byte for byte, key order included), commits, trailers and PR bodies are
      unchanged; existing test assertions stay as they are (only setup and imports may
      change). Leaves out splitting `run_chain.dart`.
  - topic: agentctl_chain_run_split
    title: Break up the chain runner
    priority: P0
    steps: [30, 45]
    depends_on: [agentctl_data_layer]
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
    title: Commands, gates and the remaining modules in place
    priority: P1
    steps: [20, 30]
    depends_on: [agentctl_chain_run_split]
    brief: |
      Moves the hand-rolled dispatch in `lib/agentctl.dart` onto `package:args`
      `CommandRunner` in the presentation layer, one `Command` class per subcommand resolved
      from the container, so a new command is a new file. Gate commands (red, green, polish,
      check, quick, plan-check, docs-check, deps, …) share one gate interface and a freezed
      result, and the chain's gate runner from the split calls them through it. Moves every
      module the other features don't (spec, milestone, config, estimates, diff coverage,
      flutter tests, gate cache, docs check, board, briefs, feature lifecycle, entry) into
      its area's layers, splitting `github.dart`, `feature.dart`, `board.dart`, `entry.dart`,
      `briefs.dart`, `plan_check.dart` and `orchestrator_gates.dart` by responsibility, and
      deletes the 400-line allowlist: after this feature no `lib/` file is over the cap.
      Steps are `tdd: refactor`. Command names, flags, JSON output and exit codes stay
      exactly as they are, since `justfile` recipes and hooks call them. Pure refactor.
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
      - agentctl_self_hosting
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
refactor (features 3–5); `just lint` enforces the layer boundaries in `tool/agentctl`; the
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

### agentctl_foundation

The app's folder layout, packages (`get_it`, `injectable`, `freezed`, `json_serializable`,
`fpdart`, `mocktail`), codegen, boundary check, structure test with the 400-line allowlist and
`tool/agentctl/AGENTS.md`. A human chain for the workspace files, then the first self-hosted
chain; moves no logic. Today the allowlist holds ten files: `agentctl.dart`,
`commands/plan_check.dart`, `commands/orchestrator_gates.dart`, `orchestrator/briefs.dart`,
`orchestrator/repo.dart`, `orchestrator/claude.dart`, `orchestrator/entry.dart`,
`orchestrator/feature.dart`, `orchestrator/github.dart` and `orchestrator/run_chain.dart`.

### agentctl_data_layer

Domain interfaces and `data/` adapters for git, `gh`, `claude`, shell, clock, filesystem and
sandbox, returning `Either<Failure, T>` over freezed DTOs, registered in the container, with one
shared set of mocktail fakes migrated test file by test file. Shrinks `claude.dart`, `repo.dart`
and the CLI half of `github.dart` off the allowlist. No behaviour change.

### agentctl_chain_run_split

`ChainRun` split into a `Phase` pipeline, ladder, review pipeline, gate runner, commits and
GitHub reporting, one collaborator per step, each with its slice of `run_chain_test.dart`.
Takes `run_chain.dart` off the allowlist.

### agentctl_commands

`CommandRunner` with one class per command, a shared gate interface the split's gate runner
calls, and every remaining module moved into its area's layers. Deletes the allowlist. CLI
contract unchanged.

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
features 2–7, the fast suite included.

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
| agentctl_self_hosting | P0 | L | 3 | 10-07 → 10-09 |
| agentctl_foundation | P0 | M | 2 | 10-10 → 10-11 |
| agentctl_data_layer | P0 | L | 4 | 10-12 → 10-15 |
| agentctl_chain_run_split | P0 | XL | 5 | 10-16 → 10-20 |
| agentctl_commands | P1 | L | 3 | 10-21 → 10-23 |
| declared_dependencies | P1 | M | 2 | 10-24 → 10-25 |
| agentctl_test_pyramid | P1 | L | 4 | 10-26 → 10-29 |
| linked_plan_notes | P1 | L | 3 | 10-30 → 11-01 |
| plan_amendment | P1 | M | 2 | 11-02 → 11-03 |
| dependency_upgrades | P2 | M | 2 | 11-04 → 11-05 |
| spec_notes_migration | P2 | M | 2 | 11-06 → 11-07 |
| agentctl_docs | P2 | M | 2 | 11-08 → 11-09 |

Milestone due 2026-11-09. The human-only features (`agentctl_self_hosting`, `agentctl_docs`)
have no `planned_steps` on the board, so their days are an estimate only.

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
