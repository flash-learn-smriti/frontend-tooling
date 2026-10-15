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

- **A1** — Given a temp directory, when `IoFileStore.write(path, text)` then `read(path)`,
  then `Right(text)`, parents were created, and `read` of a missing path is
  `Left(Failure.fileSystem(path, reason))` with the OS message as `reason` — nothing throws.
- **A2** — Given an existing file, when `writeAtomic(path, text)`, then the content is
  replaced, no `<path>.tmp` remains, and a stray `<path>.tmp` left by a kill never changes
  what `read(path)` returns.
- **A3** — Given a missing file, when `append(path, line)` twice, then the file holds
  `line\nline\n`; `delete` of a missing path is `Right(unit)`; `delete(dir, recursive: true)`
  removes a tree; `createDir` creates every missing parent.
- **A4** — Given a tree with a file, a directory and a symlink, then `type` answers
  `file`/`directory`/`notFound`, and `link` only with `followLinks: false`; `list(dir)`
  returns its entries with their types sorted by path, `recursive: true` descends;
  `list` of a missing directory is a `Left`; `stat` gives type, mtime and size and
  `setModified` changes the mtime.
- **A5** — Given an `openAppend` sink, when `writeln` is called per stdout line and once
  with `# stderr: …`, then after `close` the file equals today's transcript (append mode:
  earlier content kept, parent created).
- **A6** — Given every ledger row kind as the orchestrator writes it today, when
  `jsonEncode(row.toJson())`, then the string equals the literal the current map literal
  produces (`ts` first when written by the `Ledger`, conditional keys only when present,
  `cost_usd` `0` on a reconciled agent row); `InProgress`, `HaltRecord` and `LockRecord`
  JSON likewise.
- **A7** — Given the real `lib/` tree, when the structure test runs, then no hand-written
  file outside `lib/src/workspace/data/` (and the rule file) matches `File(`, `Directory(`, `Link(`, `File.`, `Directory.`,
  `FileSystemEntity`, `RandomAccessFile`, `IOSink`, `FileMode`, `FileLock` or
  `DateTime.now(`.
- **A8** — Given a `FakeClock`, when the ledger appends, a lock is taken, a damaged state
  file is quarantined, the status heartbeat refreshes `current.json`, `newSpec`/`progress`
  stamp a date, `tracking`/`publish-plan` pick today, and `deps` marks a resolve, then every
  timestamp is the fake's and none is `DateTime.now()`.
- **A9** — Given another process holding `run.lock`, when `IoLockStore.acquire`, then
  `Left(Failure.gate('another chain run holds <path> (pid <n>)'))`; when free, the file holds
  `{"pid":<pid>,"started":"<UTC ISO>"}` with no newline and the lock is held until `release`.
- **A10** — Given a ledger written by today's orchestrator (every kind, an unknown kind, a
  half line), when `rows()`, then each row parses to the case it was written as, the unknown
  kind survives as `LedgerRow.unknown`, the half line is skipped and counted, and
  `run_notes_test`'s expected notes and costs are unchanged.
- **A11** — Given `tool/agentctl/config.yaml` as committed, when the config repository
  loads it, then the values equal today's; given each malformed shape `config_test.dart`
  covers, then the `Failure.parse` message folded by `orThrow` equals today's `GateError`
  text word for word; given no file, then the board is null and the rest are defaults.
- **A12** — Given the structure test, then `config.dart` is not on the line-cap allowlist
  and no allowlist entry is stale.
- **A13** — Given an fs failure a caller catches today (`FileSystemException` in the crash
  log, the SDK writability probe, the secret scan read; `PathNotFoundException` in the config
  reader), then the caller folds the `Left` and surfaces the same outcome as today — the
  secret-scan text with the OS message (`Permission denied`) where Dart's generic
  `Cannot open file` was.
- **A14** — Given `MemoryFileStore`, when the contract cases of A1–A4 run against it, then
  it answers like `IoFileStore`.
- **A15** — Given `status.json` after `update(chain, state)` then `update(key, role, model)`,
  then the keys are in the fixed order `pid, since, chain, key, role, model, state,
  last_event` with `until` only while sleeping, and `agentctl status` renders as today.
- **A16** — Given the container, then `FileStore` resolves to an `IoFileStore` and
  `LockStore` to an `IoLockStore`.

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

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
