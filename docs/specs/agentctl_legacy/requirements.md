---
tags:
  - spec
topic: agentctl_legacy
status: In progress
created: 2026-11-04
issue: "[#410](https://github.com/Shakleen/smriti-frontend/issues/410)"
estimate_steps: 60
estimate_days: 6
self_hosting: true
coverage_floor: 89.9
planned_steps: 132
planned_days: 14
actual_days: 2.2
steps_per_day_actual: 60.0
---
# Agentctl legacy

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-11-04 |
| **Last updated** | 2026-11-07 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.11+1 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#410](https://github.com/Shakleen/smriti-frontend/issues/410) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/flash-learn-smriti/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_legacy` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_legacy` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_legacy` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Core rules | Done | 4 | — |
| 02 | Barrels | Done | 7 | — |
| 03 | Splits typedefs | Done | 7 | — |
| 04 | Typedefs host env | Done | 7 | — |
| 05 | Env deps | Done | 7 | — |
| 06 | Env entry | Done | 7 | — |
| 07 | Git methods | Done | 7 | — |
| 08 | Git callers | Done | 7 | — |
| 09 | Git plan defaults | Done | 7 | — |
| 10 | Defaults state | Done | 7 | — |
| 11 | Defaults workspace | Done | 8 | — |
| 12 | Defaults rule | Done | 7 | — |
| 13 | Moves workspace | Done | 7 | — |
| 14 | Moves workspace plan | Done | 7 | — |
| 15 | Moves gates domain | Done | 7 | — |
| 16 | Moves gates | Done | 7 | — |
| 17 | Moves chain | Done | 7 | — |
| 18 | Moves feature | Done | 7 | — |
| 19 | Moves reporting | Done | 4 | — |
| 20 | Final | Ready for review | 4 | 2026-11-07 |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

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

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

Pure refactor of `tool/agentctl`: no command, flag, JSON output, exit code, log line or error
text changes ([[specs/agentctl_legacy/notes/a11_cli_unchanged|A11]],
[[specs/agentctl_legacy/notes/a10_errors_unchanged|A10]]). What a maintainer gets:

1. Every hand-written `lib/` file lives in `core/` or under an area's `domain/`, `data/` or
   `presentation/`, per the [[specs/agentctl_legacy/notes/placement_map|placement map]]; the
   legacy folders and the top-level `lib/src/*.dart` files are gone, and the placement rule
   rejects any file put back there ([[specs/agentctl_legacy/notes/a1_nothing_legacy|A1]],
   [[specs/agentctl_legacy/notes/a2_placement_rejects_legacy|A2]]).
2. `core/` imports no area, except the composition root `core/di/` (any area) and the CLI base
   `core/cli/` (areas' `domain/` only) ([[specs/agentctl_legacy/notes/a3_core_imports|A3]]).
3. The re-export barrels and the [[specs/agentctl_legacy/notes/git_hub|GitHub]] and `Board` typedefs are gone, so every import the
   boundary check judges is the real one.
4. No `const` system-adapter default outside `data/`: callers pass the adapter, commands resolve
   it from the container, and the construction rule rejects a system adapter built anywhere but
   `data/`, `core/di/` and `lib/agentctl.dart` ([[specs/agentctl_legacy/notes/a4_adapters_at_the_edges|A4]]).
5. No `Platform.environment` read outside `workspace/data/`: the process environment arrives
   through [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]], and the direct-I/O
   rule reports a read anywhere else ([[specs/agentctl_legacy/notes/a5_env_read_is_io|A5]],
   [[specs/agentctl_legacy/notes/a6_host_environment|A6]]).
6. The raw `ws.git` calls of the files named in the overview, plus `agent_env`,
   `package_baselines` and `plan_check`, go through new
   [[specs/agentctl_legacy/notes/git_repository_interface|git methods]]
   ([[specs/agentctl_legacy/notes/a7_git_refs_and_files|A7]],
   [[specs/agentctl_legacy/notes/a8_git_listing|A8]],
   [[specs/agentctl_legacy/notes/a9_git_worktrees|A9]]).
7. Every test keeps its name and assertions, and moves with the file it tests; the three rule
   cases the new rules contradict are the only renamed ones
   ([[specs/agentctl_legacy/notes/a12_tests_kept|A12]]).

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about, one behaviour note each (template
     `spec_behaviour`), listed here as one link per note. The planner derives the rest with you,
     and every step's tests trace back to one of these. Number them A1, A2, ... -->

- [[specs/agentctl_legacy/notes/a1_nothing_legacy|A1 — nothing outside core and the areas]]
- [[specs/agentctl_legacy/notes/a2_placement_rejects_legacy|A2 — placement rejects the legacy spots]]
- [[specs/agentctl_legacy/notes/a3_core_imports|A3 — what core may import]]
- [[specs/agentctl_legacy/notes/a4_adapters_at_the_edges|A4 — system adapters are built at the edges]]
- [[specs/agentctl_legacy/notes/a5_env_read_is_io|A5 — an environment read is direct I/O]]
- [[specs/agentctl_legacy/notes/a6_host_environment|A6 — the host environment]]
- [[specs/agentctl_legacy/notes/a7_git_refs_and_files|A7 — top level, files at a revision, merge base]]
- [[specs/agentctl_legacy/notes/a8_git_listing|A8 — listing files and commits]]
- [[specs/agentctl_legacy/notes/a9_git_worktrees|A9 — worktrees, common dir, config]]
- [[specs/agentctl_legacy/notes/a10_errors_unchanged|A10 — error texts unchanged]]
- [[specs/agentctl_legacy/notes/a11_cli_unchanged|A11 — the CLI unchanged]]
- [[specs/agentctl_legacy/notes/a12_tests_kept|A12 — tests kept]]

## States

<!-- Empty, loading, error, offline, first-run, one item, hundreds of items. -->

Not a UI change. The states that matter are git's: outside a repository, a missing path at a
revision, no merge base, an unset config key, a linked worktree (A7–A9), and an unset
environment variable (A6). Each keeps today's outcome (A10).

## Breakpoints

<!-- What differs between mobile (< 600), tablet (< 1024) and desktop — and what doesn't. -->

None: `tool/agentctl` is a command-line tool.

## Deletions and replaced behaviour

<!-- Existing widgets, routes, strings, tables or shortcuts this removes or changes. -->

- `lib/src/commands/`, `lib/src/orchestrator/` and every `lib/src/*.dart`: moved per the
  placement map; no re-export is left at an old path.
- Barrels `config.dart`, `shell.dart`, `git.dart`, `orchestrator/claude.dart`,
  `orchestrator/board.dart`, `orchestrator/github.dart`; typedefs `GitHub` and `Board`.
- `Workspace.discover`: replaced by `topLevel()` on the git repository.
- `legacyFolders` in `core/layout/layout_rules.dart`, and the `orchestrator/entry.dart`
  exemption of the construction rule.
- Every `const` system-adapter default outside `data/`, and every `Platform.environment` read in
  `lib/` outside `workspace/data/`.

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain); agentctl's own line
  coverage stays at or above `coverage_floor`.
- Every chain ends with the whole agentctl suite green.

## Out of scope

<!-- What this change explicitly does not do. -->

- The `out`/`run` escape hatches of the git repository and their callers; `repo.dart`'s own git
  calls; `gates/data/archive_base_tests.dart` (a data file may shell out).
- Defaults inside `data/` files (`IoShell`'s process control, `ConfigRepository`'s files).
- `bin/gen.dart`'s `ENV` read (an entry point), and the comment in `tool/agentctl_trusted.sh`
  naming `lib/src/spec.dart` (a protected path).
- `docs/` (the guides that name legacy paths are the `agentctl_docs` feature's).
- Mirroring the multi-subject flat tests (`orchestrator_units_test.dart`, `workflow_git_test.dart`,
  `e2e/`) under `test/`.

## Wireframes

<!-- Put images in this spec's assets/ folder and embed them: ![[specs/agentctl_legacy/assets/mobile.png]].
     Sketch with Excalidraw ("Create new drawing and embed into active document"); it lands in
     assets/ with an SVG export beside it. Flows and state machines: a mermaid block instead. -->

None.

## Open questions

<!-- Anything you already know is undecided. The planner will grill you on the rest. -->

- The full `tool/agentctl` suite times out several e2e and codegen cases at the default
  concurrency on this machine (6 to 13 per run); serially, and at `-j 4`, all pass. The chain
  gate runs the suite at the default concurrency, so it can halt on them; D17.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
