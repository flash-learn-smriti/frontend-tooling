---
tags:
  - spec
topic: agentctl_filesys
status: In progress
created: 2026-10-13
issue: "[#281](https://github.com/Shakleen/smriti-frontend/issues/281)"
estimate_steps: 35
estimate_days: 4
self_hosting: true
planned_steps: 57
planned_days: 6
actual_days: 1.7
steps_per_day_actual: 33.5
---
# Agentctl filesys

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-13 |
| **Last updated** | 2026-10-15 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.8+2 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#281](https://github.com/Shakleen/smriti-frontend/issues/281) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_filesys` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_filesys` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_filesys` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | File store | Done | 8 | — |
| 02 | Io callers | Done | 17 | — |
| 03 | Clock locks | Done | 6 | — |
| 04 | Ledger rows | Done | 15 | — |
| 05 | Config | Ready for review | 11 | 2026-10-15 |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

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

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. Every filesystem access of `tool/agentctl/lib` goes through one synchronous
   [[specs/agentctl_filesys/notes/file_store|FileStore]] domain interface whose adapter
   returns `Either<Failure, T>`; `dart:io`'s `File`, `Directory`, `FileSystemEntity`,
   `RandomAccessFile` and `IOSink` appear only in `lib/src/workspace/data/`, and a structure
   test holds the tree to it.
2. `Workspace.exists/read/write` keep their signatures and delegate to the store, so the
   ~150 `ws.*` call sites don't change; the `writeAtomic`/`appendLine`/`readJson` helpers
   keep theirs too.
3. The claude transcript is written through the store (`openAppend`), line for line as today.
4. The run and machine locks go through a `LockStore` port; the lock file's content is a
   freezed `LockRecord`.
5. Every remaining `DateTime.now()` (ledger `ts`, lock `started`, quarantine suffix, the
   status heartbeat, spec dates, board dates, `deps` mtimes) reads the injected `Clock`.
6. Ledger rows are a freezed sealed union, one case per row shape, with a hand-written
   `toJson` in today's key order and a `fromJson`; every writer and every reader
   (`run_stats`, `run_notes`, `pr_body`, the chain run) uses the union.
7. `InProgress`, `HaltRecord` and the status file content are freezed; `config.yaml` is read
   into freezed `AgentctlConfig`, `BoardConfig`, `Budgets`, `LadderConfig` and `ForbidRule`
   through a `ConfigRepository` whose validation errors are today's texts word for word.
8. Every file agentctl writes is byte for byte what it writes today, with one documented
   exception: `status.json` gets a fixed key order.
9. `config.dart` comes off the 400-line allowlist; every existing test keeps its name and
   its assertions.

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about. The planner derives the rest with
     you, and every step's tests trace back to one of these. Number them A1, A2, ... -->

- [[specs/agentctl_filesys/notes/a1_given_a_temp_directory|A1 — Given a temp directory]]
- [[specs/agentctl_filesys/notes/a2_given_an_existing_file|A2 — Given an existing file]]
- [[specs/agentctl_filesys/notes/a3_given_a_missing_file|A3 — Given a missing file]]
- [[specs/agentctl_filesys/notes/a4_given_a_tree_with_a_file|A4 — Given a tree with a file]]
- [[specs/agentctl_filesys/notes/a5_given_an_openappend_sink|A5 — Given an openAppend sink]]
- [[specs/agentctl_filesys/notes/a6_given_every_ledger_row_kind_as|A6 — Given every ledger row kind as]]
- [[specs/agentctl_filesys/notes/a7_given_the_real_lib_tree|A7 — Given the real lib/ tree]]
- [[specs/agentctl_filesys/notes/a8_given_a_fakeclock|A8 — Given a FakeClock]]
- [[specs/agentctl_filesys/notes/a9_given_another_process_holding_run_lock|A9 — Given another process holding run.lock]]
- [[specs/agentctl_filesys/notes/a10_given_a_ledger_written_by_today|A10 — Given a ledger written by today's]]
- [[specs/agentctl_filesys/notes/a11_given_tool_agentctl_config_yaml_as|A11 — Given tool/agentctl/config.yaml as committed]]
- [[specs/agentctl_filesys/notes/a12_given_the_structure_test|A12 — Given the structure test]]
- [[specs/agentctl_filesys/notes/a13_given_an_fs_failure_a_caller|A13 — Given an fs failure a caller]]
- [[specs/agentctl_filesys/notes/a14_given_memoryfilestore|A14 — Given MemoryFileStore]]
- [[specs/agentctl_filesys/notes/a15_given_status_json_after_update_chain|A15 — Given status.json after update(chain]]
- [[specs/agentctl_filesys/notes/a16_given_the_container|A16 — Given the container]]

## States

Not a UI feature. The states that matter are a missing file (every read is `Left`, never a
throw), a half-written file (ledger half line skipped; state file quarantined), a lock held
elsewhere, and a `config.yaml` that is absent (defaults) or malformed (today's error text).

## Breakpoints

None — a command-line tool.

## Deletions and replaced behaviour

- `Ledger.append(Map)` is deleted (`record(LedgerRow)` replaces it); `Ledger.read()` stays
  as the raw view.
- `ConfigReader`, `_configText`, and the static `X.load(ws, read:)` shims go; `config.dart`
  becomes an export barrel.
- `RunLock` keeps its API but holds a `HeldLock` from the `LockStore`.
- `status.json` key order becomes fixed (A15) — the one byte change.
- Uncaught `FileSystemException`s become `GateError('<path>: <reason>')` through `orThrow()`
  (crash paths only; every caught site keeps its outcome, A13); the secret-scan failure text
  carries the OS message; invalid YAML in `config.yaml` is a `Failure.parse` (a `GateError`
  through `orThrow`) instead of an uncaught yaml exception.

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- No step's `verify:` runs `test/run_chain_test.dart` (about 13 minutes); the check gate
  does when a step edits a file it imports.

## Out of scope

- `ReviewState`, `Finding` and the run state (`agentctl_chain_run_split`);
  `Platform.environment` and injecting the store into every class (`agentctl_commands`).
- `chmod` of the snapshotted hooks stays a `ws.shell.run('chmod', …)`.
- `Usage` stays a hand-written class (moved into the chain domain).
- Property tests: `fuzz_support` depends on Flutter.
- Moving `InProgress`, `HaltRecord`, `Ledger`, `StatusFile` or `Workspace` out of the legacy
  folders: they become freezed or store-backed in place.

## Wireframes

None.

## Open questions

None left after planning; see the Decisions table in `plan.md`.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
