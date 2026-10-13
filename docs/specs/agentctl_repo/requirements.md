---
tags:
  - spec
topic: agentctl_repo
status: In progress
created: 2026-10-07
issue: "[#260](https://github.com/Shakleen/smriti-frontend/issues/260)"
estimate_steps: 40
estimate_days: 4
self_hosting: true
planned_steps: 56
planned_days: 6
actual_days: 5.0
steps_per_day_actual: 11.2
---
# Agentctl repo

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-07 |
| **Last updated** | 2026-10-13 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.6.0+2 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#260](https://github.com/Shakleen/smriti-frontend/issues/260) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_repo` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_repo` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_repo` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Core seams | Done | 10 | — |
| 02 | Git adapter | Done | 6 | — |
| 03 | Git callers | Done | 10 | — |
| 04 | Github calls | Done | 6 | — |
| 05 | Github adapters | Done | 6 | — |
| 06 | Agents | Done | 7 | — |
| 07 | Composition | Ready for review | 11 | 2026-10-13 |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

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

Planning split it (D2 in `plan.md`): the filesystem seam and the ledger, state-file and
`config.yaml` DTOs move to a follow-up feature, `agentctl_files_and_dtos`, so this one is the
process-facing half: git, `gh`, the board, claude, the gate sandbox, process control and the
clock, with `Either` at their domain interfaces and the container wiring.

## Functional requirements

Terms: [[specs/agentctl_repo/notes/failure_bridge|failure bridge]],
[[specs/agentctl_repo/notes/run_scope|run scope]],
[[specs/agentctl_repo/notes/additive_migration|additive migration]],
[[specs/agentctl_repo/notes/test_support|test support]], [[specs/agentctl_repo/notes/fake_clock|FakeClock]]. Scope was split during planning: the
filesystem and the ledger, state and config DTOs moved to a follow-up feature (D2 in `plan.md`).

1. git runs through `GitRepositoryInterface` (`workspace` area), whose `data/` adapter returns
   `Either<Failure, T>`, in every module this feature rewires; no `Git` class is left (the raw
   `ws.git` calls D17 lists move in `agentctl_commands`).
2. `gh` runs only through `GitHubRepositoryInterface` and `BoardRepositoryInterface` (`github`
   area); their adapters parse `gh` JSON into freezed DTOs mapped to freezed entities, and
   every caller (chain run, feature lifecycle, tracking, stack, milestones) folds their
   `Either` with `orThrow()`. The old names `GitHub` and `Board` remain only as typedefs of the
   new interfaces until `agentctl_commands` moves their users (D8 in `plan.md`).
3. `claude` runs only through `AgentRunner` (`agents` area), which returns
   `Either<Failure, AgentOutcome>`; its stream is parsed into a freezed event DTO union.
4. The gate sandbox (`run.sh`) runs only through `SandboxLauncher` (`gates` area); process
   groups, pid liveness, the bubblewrap probe and `id -u` only through `ProcessControl`
   (`workspace` area); the chain run, retries, the status file, the supervisor and the claude
   watchdog read time through `Clock` (`workspace` area); the remaining `DateTime.now()` calls
   go with the follow-up feature (D12).
5. Every adapter is registered in the container; a run's runtime values (`Workspace`,
   `InfraRetry`, `StatePaths`, the `Ledger`) are registered in a run scope, and the entry
   points resolve from it or construct (D16). No class outside the entry points constructs
   `Repo` or a git, `gh`, board, claude, shell or sandbox adapter (A8); stateless system adapters
   (`SystemClock`, `IoProcessControl`) may be `const` defaults; `ChainRun` gets its `Repo`, `Ledger`, `InfraRetry` and `Clock` injected.
6. Today's error text is kept: an adapter's `Left` carries the exact `GateError` or
   `InfraFailure` text it replaces, and `orThrow()` rethrows that same exception.
7. `test/support/` holds the shared fakes (`extends Fake implements …`) and one mocktail
   `Mock` per new interface; `test/_fake_github.dart`, `_fake_board.dart`,
   `_recording_shell.dart` and `_flutter_shell.dart` are gone.
8. `orchestrator/claude.dart`, `orchestrator/repo.dart` and `orchestrator/github.dart` are at
   or under 400 lines (or gone) and off the line-cap allowlist.
9. Pure refactor: CLI, JSON outputs, commits, trailers, PR bodies and halt texts are unchanged
   (one exception, D20 in `plan.md`); every existing test case name passes with its matchers
   unchanged; only setup, imports and a receiver inside an `expect` change (D14).

## Acceptance examples

- **A1** — Given `gh` exits 1 with `HTTP 502` on `pr list`, when `GitHubRepository.findPr` runs without a retry, then it returns `Left(Failure.gate('gh pr list --head … failed: …', transient: true))`, and `orThrow()` on it throws a `GateError` with exactly that message and `transient: true` — today's text and flag.
- **A2** — Given an operation whose `Left` stays transient past the retry budget, when `InfraRetry.runEither` gives up, then it returns `Left(Failure.infra(what, last))`, and `orThrow()` throws an `InfraFailure` whose `what` and `lastError` are today's, so its message reads `<what>: still failing after retries: <last>`.
- **A3** — Given the JSON `gh pr list --json` prints, when it is parsed into a `PullRequestDto` and mapped, then the `PullRequest` has the number, url, state, draft flag, base (`baseRefName`), head (`headRefName`), head sha (`headRefOid`), body and linked issues (`closingIssuesReferences`) today's mapper gives; a REST issue's lower-case `state` is upper-cased, as `_issue` does today.
- **A4** — Given a repository with a modified, an added, a deleted, a renamed and an untracked file, when `GitRepository.dirty()` and `changesSince('HEAD')` run, then they return the same paths and `Change` values `Git.dirty()` and `Git.changesSince` return today; a failing git command returns `Left(Failure.gate('git <args> failed: <stderr>'))`.
- **A5** — Given a claude stream with an `init` line (one `mcp__` tool), two `assistant` lines of one message id and one of another, a rejected `rate_limit_event`, a `result` line and a garbage line, when `StreamParser` reads it, then calls, usage, first and peak context, tools, leaked tools, `rejectedUntil` and the `AgentOutcome` equal today's; the garbage line is skipped.
- **A6** — Given the claude process cannot be started (`Process.start` throws, e.g. its worktree directory is missing), when `ClaudeCli.run` launches, then it returns `Left(Failure.process(<executable>, 127, <error>))` instead of throwing, and the chain run halts at that unit with that message (D20).
- **A7** — Given `configureDependencies(GetIt.asNewInstance())` and a run scope pushed with a `Workspace`, an `InfraRetry`, `StatePaths` and a `Ledger`, when the interfaces are resolved, then each is its `data/` implementation, and the `Ledger` is the one instance the scope holds; popping the scope removes them.
- **A8** — Given a `lib/` file outside `lib/src/core/di/` and `lib/src/*/data/` that calls `Repo(`, `Git(`, `GhCli(`, `GhBoard(`, `ClaudeCli(`, `IoShell(`, `GitRepository(`, `GitHubRepository(`, `BoardRepository(` or `RunShLauncher(`, when the structure test runs, then it reports `<path>:<line>: constructs <Type>`; generated files, the entry points `lib/agentctl.dart` and `lib/src/orchestrator/entry.dart` (D16), a class's own constructor declaration and test files are exempt.
- **A9** — Given `SystemClock`, when `now()` is read and `sleep(d)` awaited, then `now()` lies between two `DateTime.now()` reads around it and `sleep` waits at least `d`; `FakeClock` advances `now()` by every `sleep` and records the durations.
- **A10** — Given a process group started with `setsid`, when `ProcessControl.killGroup(pid)` runs, then no member is left and `isAlive(pid)` is false; `isAlive` of this process is true; `userId()` equals `id -u`.
- **A11** — Given `SandboxLauncher.run(['flutter', '--version'], …)`, when it runs, then it calls `bash <run.sh> flutter --version` with the given cwd, env and timeout and returns the process result as today's call sites read it (exit code as data, 124 on timeout).
- **A12** — Every test case name in `tool/agentctl/test` at the feature's start exists and passes at its end, with the package's total assertion count not lower (the `tdd: refactor` gate); `structure_test.dart` passes with `claude.dart`, `repo.dart` and `github.dart` off the allowlist.

## States

Not a UI change. Each adapter call has two outcomes: `Right` with today's value, or `Left` with a
`Failure` whose text is today's error; `orThrow()` turns a `Left` back into today's exception.

## Breakpoints

None — a CLI tool.

## Deletions and replaced behaviour

- `lib/src/git.dart`'s `Git` class, `GhCli`, `GhBoard`, the throwing `GitHub` and `Board`
  interfaces (their names stay as typedefs, D8), and the transitional `LegacyOrThrow` (added and
  removed inside this feature).
- The raw `ws.git(...)` calls in `gate_cache`, `spec`, `trusted_root`, `native_assets`, `deps`,
  `docs_check`, `entry` and `Workspace.discover` are **not** replaced: they move with their
  modules in `agentctl_commands` (D17).
- The top-level `killGroup`, `processAlive`, `probeNestedUserns` and the `id -u` call in
  `sandboxLayout` (moved into `ProcessControl`).
- `ChainRun`'s `sleep`/`now` parameters (→ `Clock`) and its own `Repo`, `Ledger` and
  `InfraRetry` (→ injected; one `Ledger` per run instead of two on the same file).
- `test/_fake_github.dart`, `test/_fake_board.dart`, `test/_recording_shell.dart`,
  `test/_flutter_shell.dart` and `FakeRunner` in `run_chain_test.dart` (→ `test/support/`).
- Three entries of `lineCapAllowlist`.

## Non-functional requirements

- ≥ 90 % line coverage on every new or changed lib file (per chain). For agentctl the chain
  gate's diff coverage does not measure it; it holds by every new branch having a named case
  (as app_style_structure D21).
- The trusted build compiles without codegen: generated files are committed.
- A refactor step's `verify:` names every test file that exercises the code it changes, one
  import hop beyond the files it edits (D18 in `plan.md`).

## Out of scope

- `File`/`Directory`/`FileSystemEntity` behind a filesystem interface, and freezed DTOs for
  ledger rows, state files and `config.yaml` (`config.dart` off the allowlist): the follow-up
  feature `agentctl_files_and_dtos` (D2).
- `Platform.environment` reads (`agentctl_commands`).
- Splitting `run_chain.dart`, and `ReviewState`, `Finding` and run state as freezed
  (`agentctl_chain_run_split`).
- `package:args` `CommandRunner` and moving the command modules into areas
  (`agentctl_commands`).
- Replacing `Halt` with `Either` inside the chain.
- Docs under `docs/guides` and `docs/workflow` (`agentctl_docs`).

## Wireframes

None — a CLI tool. The migration order per interface is in
[[specs/agentctl_repo/notes/additive_migration|additive migration]].

## Open questions

None open; see the Decisions table in `plan.md`.

## Decisions

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
