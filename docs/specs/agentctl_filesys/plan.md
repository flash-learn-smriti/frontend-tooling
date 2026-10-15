---
tags:
  - spec
topic: agentctl_filesys
format: 2
---
# Agentctl filesys — plan

Requirement: [[specs/agentctl_filesys/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (its feature `agentctl_files_and_dtos`, the half split off
[[specs/agentctl_repo/plan|agentctl_repo]] by its D2). Builds on that feature's seams —
[[specs/agentctl_repo/notes/clock|Clock]], `Failure` and `orThrow()`, the run scope and the
construction rule — all on `dev` since #289.

Every chain is an agent chain on `tool/agentctl` under `self_hosting: true`; there is no human
chain. Rules: [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]],
[[specs/agentctl_filesys/notes/store_defaults|store defaults]],
[[specs/agentctl_filesys/notes/byte_identity|byte identity]],
[[specs/agentctl_filesys/notes/direct_io_rule|direct-io rule]].
Interfaces and entities: [[specs/agentctl_filesys/notes/file_store|FileStore]],
[[specs/agentctl_filesys/notes/io_file_store|IoFileStore]],
[[specs/agentctl_filesys/notes/memory_file_store|MemoryFileStore]],
[[specs/agentctl_filesys/notes/line_sink|LineSink]],
[[specs/agentctl_filesys/notes/lock_store|LockStore]],
[[specs/agentctl_filesys/notes/ledger_row|LedgerRow]],
[[specs/agentctl_filesys/notes/status_record|StatusRecord]],
[[specs/agentctl_filesys/notes/config_repository|ConfigRepository]].
Legacy types the steps touch: [[specs/agentctl_filesys/notes/state_paths|StatePaths]],
[[specs/agentctl_filesys/notes/in_progress|InProgress]],
[[specs/agentctl_filesys/notes/halt_record|HaltRecord]],
[[specs/agentctl_filesys/notes/status_file|StatusFile]],
[[specs/agentctl_filesys/notes/run_lock|RunLock]],
[[specs/agentctl_filesys/notes/trusted_root|TrustedRoot]],
[[specs/agentctl_filesys/notes/system_clock|SystemClock]],
[[specs/agentctl_filesys/notes/fake_clock|FakeClock]],
[[specs/agentctl_filesys/notes/gate_error|GateError]],
[[specs/agentctl_filesys/notes/chain_run|ChainRun]],
[[specs/agentctl_filesys/notes/claude_cli|ClaudeCli]],
[[specs/agentctl_filesys/notes/io_lock_store|IoLockStore]],
[[specs/agentctl_filesys/notes/random_access_file|RandomAccessFile]],
[[specs/agentctl_filesys/notes/file_system_exception|FileSystemException]].

> [!note] Gate time stays 40 minutes
> `test/run_chain_test.dart` (about 13 minutes) runs at the check gate of every step that edits
> a file it imports directly (`run_chain.dart`, `entry.dart`, `ledger.dart`, `status.dart`,
> `retry.dart`, `repo.dart`, `secrets.dart`, …) — most steps here. `step_gate_minutes: 40`
> on `dev` covers it (agentctl_repo D29). It is never in a `verify:`.

## Decisions

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Flag | `self_hosting: true` added to requirements.md by the planner (the feature was started without `SELF_HOSTING=1`); `publish-plan` commits it. *(planner)* |
| D2 | Real scope | 46 lib files touch the filesystem (about 210 direct `dart:io` lines, 150 `Workspace.exists/read/write`, 28 `writeAtomic`/`appendLine`/`readJson`), not 30 files; the op set includes bytes, recursive lists with entity types, copy, rename, mtime read and set, symlink resolution, temp dirs, an append sink and an fcntl lock. All of it migrates; ledger readers migrate too. (user) |
| D3 | FileStore shape | Synchronous, absolute paths, `Either<Failure, T>` out of every operation that can fail; `exists`, `type` and `stat` are plain values (they cannot fail: `statSync` answers `notFound`). (user: no objection) |
| D4 | Method set | `read`, `readBytes`, `write`, `writeAtomic`, `append`, `exists`, `type`, `list`, `createDir`, `delete`, `rename`, `copy`, `stat`, `setModified`, `resolveLinks`, `createTemp`, `openAppend` — one interface, the adapter split into `part` files. `chmod` stays a `ws.shell.run` (a process, not a file op). (user: no objection) |
| D5 | Workspace | `Workspace(root, shell, {gitDir, FileStore files = const IoFileStore()})` keeps its throwing `exists/read/write(rel)` as a facade over `files`; legacy code reaches the store through `ws.files` where it has a `Workspace`, else a `FileStore files = const IoFileStore()` parameter or field. An area data file outside `workspace/` cannot name `IoFileStore` (import layers): `ClaudeCli` takes `required FileStore files` (two construction sites), `ghCommand` uses `createTempDir`/`deleteTree` helpers with defaults in the legacy `state_file.dart` ([[specs/agentctl_filesys/notes/store_defaults|store defaults]]). (user: no objection) |
| D6 | Seam goal | "No `dart:io` file API outside `lib/src/workspace/data/`", pinned by a `core/layout` rule in `structure_test.dart`; `const IoFileStore()`, `const IoLockStore()` and `ConfigRepository(path)` defaults are allowed in legacy classes like `SystemClock` (agentctl_repo D16) and are not added to `constructedOnlyInData`. Injecting the store into every class is `agentctl_commands`'. (user) |
| D7 | Error semantics | A failing op is `Left(Failure.fileSystem(path, reason))`, `reason` the `OSError` message (`e.osError?.message ?? e.message`); `orThrow()` makes it `GateError('<path>: <reason>')`. Behaviour changes, all on failure paths: an fs exception that escaped uncaught today surfaces as that `GateError`; the secret-scan text carries the OS message (`Permission denied`) where it carried Dart's `Cannot open file`; invalid YAML in `config.yaml` is a `Failure.parse` instead of an uncaught yaml exception. Every other site that catches `FileSystemException`/`PathNotFoundException` today folds the `Left` and keeps its text (A13). *(planner, plan-critic)* |
| D8 | Op semantics | `delete` of a missing path is `Right(unit)`; `list` returns full paths sorted; `createDir` is recursive; `write`, `writeAtomic`, `append`, `copy` and `openAppend` create parents; `append(path, line)` writes `'$line\n'` flushed; `writeAtomic` is tmp + rename with flush; `read` of invalid UTF-8 is a `Left`. *(planner)* |
| D9 | Locks | A separate [[specs/agentctl_filesys/notes/lock_store|LockStore]] port (`acquire(path, LockRecord) → Either<Failure, HeldLock>`), `IoLockStore` in `workspace/data/`; `RunLock` keeps its API over it. fcntl locking cannot be a `FileStore` method. *(planner, no objection)* |
| D10 | Transcript | `ClaudeCli` writes through `FileStore.openAppend` → [[specs/agentctl_filesys/notes/line_sink|LineSink]] (`writeln`, `close`), same lines and order. *(planner, no objection)* |
| D11 | Ledger union | [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] is a freezed sealed domain entity in `chain/domain/entities/`: one case per row *shape* (20 + `unknown`), `agent` one case with a `reconciled` flag, `watchdog` and `gateWatchdog` two cases; `toJson` and `fromJson` hand-written (json_serializable cannot reproduce conditional keys, a written `null` and `0` vs `0.0`), the class annotated `@Freezed(fromJson: false, toJson: false)` — freezed 4 otherwise sees a `fromJson` factory and generates JSON code that overrides the hand-written one and expects a json_serializable part. No separate DTO: the ledger is agentctl's own format. *(planner)* |
| D12 | Ledger API | `Ledger.record(LedgerRow)` and `rows()` are added; `read()` (raw maps) stays for tests and `skippedLines`; `append(Map)` is deleted once every writer moved. Readers (`run_stats`, `run_notes`, `pr_body`, `ChainRun`) take `List<LedgerRow>`. (user: readers; planner: names) |
| D13 | `ts` | The `Ledger` stamps `ts` from its `Clock`, first, as today; `toJson` never writes it; `fromJson` reads it into the row's `ts` field (every case has one). *(planner)* |
| D14 | Status file | [[specs/agentctl_filesys/notes/status_record|StatusRecord]] with the fixed order `pid, since, chain, key, role, model, state, until, last_event`, nulls omitted: the one byte change ([[specs/agentctl_filesys/notes/byte_identity|byte identity]]). (user) |
| D15 | In place | `InProgress` (ledger.dart) and `HaltRecord` (halt_memory.dart) become freezed where they are, persistence methods kept with store defaults; moving them with the run state is `agentctl_chain_run_split`'s. `LockRecord`, `StatusRecord`, `LedgerRow` and `Usage` are new or moved files in an area's domain. *(planner)* |
| D16 | Config | Entities freezed; `parseBudgets`, `parseLadder`, `parseRoles`, `parseForbidGlobal`, `parseAgentctlConfig` are pure functions over the decoded YAML node in `domain/`, returning `Left(Failure.parse('tool/agentctl/config.yaml', reason))` with today's reasons (its `message` is today's `GateError` text); each entity keeps a static `load(ws, {read})` shim until its callers moved; [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] takes the config *file* path (the trusted root's, the worktree's or a gate's `--config`), so `ConfigReader` goes. *(planner)* |
| D17 | config.dart | Shrinks below the cap in 05-01 (the line-cap entry is dropped there) and ends as an export barrel; its importers are not rewritten (`agentctl_commands`). *(planner)* |
| D18 | Clock sites | `Ledger`, `readJson`, `RunLock` (which stamps the `LockRecord`), `entry.dart`'s status callback, `agentctl.dart` (`now`, `status`), `tracking`, `feature` (publish-plan dates) and `deps.markResolved` take `Clock clock = const SystemClock()`; tests pass a `FakeClock`. *(planner, no objection)* |
| D19 | MemoryFileStore | `lib/src/workspace/data/memory_file_store.dart`, an in-memory `FileStore` for tests (and the later test pyramid); agentctl has no `test_support` package, and `plan-check` needs a `lib/` file per step. *(planner)* |
| D20 | Versions | `tool/agentctl` 0.54.2 → 0.55.0 (01-01), 0.56.0 (02-01), 0.57.0 (03-01), 0.58.0 (04-01), 0.59.0 (05-01): one minor per chain, only in the chain's first step. *(planner)* |
| D21 | Verify | A refactor step's `verify:` is `dart analyze --fatal-infos` plus up to five small direct test importers; check runs the rest; `run_chain_test.dart` never ([[specs/agentctl_filesys/notes/refactor_verify|refactor verify]]). *(planner)* |
| D22 | Byte pins | A literal-string test per row shape and per state file (`expect(jsonEncode(x.toJson()), '<literal>')`) is where byte identity is pinned; no test compares raw bytes today. *(planner)* |
| D23 | Direct-io rule | `directIoIssues(sources)` in `core/layout/direct_io_rules.dart`: after `stripComments`, a line of a non-generated file outside `lib/src/workspace/data/` matching `\b(File|Directory|Link)\(`, `\b(File|Directory)\.`, `\bFileSystemEntity\b`, `\bRandomAccessFile\b`, `\bIOSink\b`, `\bFileMode\b`, `\bFileLock\b` or `\bDateTime\.now\(` is an issue; the rule file itself is exempt. String literals are not stripped (same as the stub scan), so no step leaves these tokens in a string. *(planner)* |
| D24 | Out of scope | `ReviewState`, `Finding`, run state (`agentctl_chain_run_split`); `Platform.environment`, full injection, `GitHub`/`Board` typedefs (`agentctl_commands`); `chmod`; a freezed `Usage`. *(planner)* |
| D25 | Property tests | None: `fuzz_support` depends on Flutter; pure functions get example cases (app_style_structure D20). *(planner)* |
| D26 | Coverage | The chain gate's diff coverage doesn't measure agentctl; ≥ 90 % holds by every new branch having a named case. *(planner)* |
| D27 | Test layout | New tests mirror `lib/src/` under `test/` (`test/workspace/data/io_file_store_test.dart`); tests of a legacy file go under `test/orchestrator/`. *(planner)* |
| D28 | Codegen deliverables | A step that adds a freezed class lists its generated freezed part file as a deliverable in **Do**, and any `export` line that keeps old importers compiling; the implementer runs `agentctl gen tool/agentctl` and commits the output. Every freezed class with a hand-written `toJson`/`fromJson` (`LedgerRow`, `InProgress`, `HaltRecord`, `StatusRecord`, `LockRecord`) is annotated `@Freezed(fromJson: false, toJson: false)`. *(planner, plan-critic)* |
| D29 | Usage | `Usage` moves to `chain/domain/entities/usage.dart` (hand-written as today) with an `export` from `ledger.dart`, so `LedgerRow` doesn't import a legacy file. *(planner)* |
| D30 | Failure text for missing | `read`/`readBytes` of a missing path: `reason` is the OS text (`No such file or directory`); `resolveLinks` likewise; `list` of a missing dir likewise. *(planner)* |

## Facts found while planning

### The filesystem today

- `Workspace` (`tool/agentctl/lib/src/workspace.dart:26-35`) is the de-facto store for
  repo-relative paths: `exists` is `FileSystemEntity.typeSync != notFound` (true for links and
  dirs), `read` is `readAsStringSync`, `write` is parent mkdir + plain `writeAsStringSync`
  (not atomic). Constructed in `workspace.dart:23`, `entry.dart:157,443`,
  `feature.dart:111,213,740`.
- `state_file.dart:10-14` `writeAtomic` (tmp, flush, rename), `:30-36` `appendLine`
  (`FileMode.append`, flush), `:42-63` `readJson` (quarantine to
  `<path>.corrupt-<µs>[-n]`, `DateTime.now()` at `:56`). 20/2/6 call sites.
- Direct `dart:io` by file (approximate sites): `entry.dart` 34, `deps.dart` 19,
  `feature.dart` 19, `run_chain.dart` 15, `orchestrator_gates.dart` 14, `secrets.dart` 9,
  `state_file.dart` 9, `sdk_manifest.dart` 8, `paths.dart` 7, `native_assets.dart` 7,
  `repo.dart` 7, `polish.dart` 7, `halt_memory.dart` 6, `estimates.dart` 6, `gate_cache.dart` 6,
  `bench.dart` 6, `motion_check.dart` 6, `ledger.dart` 5, `agent_settings.dart` 5,
  `spec.dart` 5, `docs_check.dart` 4, `green.dart` 4, `locks.dart` 3, `claude_cli.dart` 3,
  `gh_command.dart` 3, `probe_context.dart` 3, `result.dart` 2, `trusted_root.dart` 1,
  `config.dart` (`PathNotFoundException` only).
- Ops outside read/write: `readAsBytesSync` (`entry.dart:235`, `gate_cache.dart:96`,
  `halt_memory.dart:126,148`, `repo.dart:356`, `secrets.dart:97`); `statSync`
  (`secrets.dart:89`), `lastModifiedSync`/`setLastModifiedSync` (`deps.dart:224,234,248`);
  `copySync` (`entry.dart:276`, `feature.dart:332`, `native_assets.dart:67`); `renameSync`
  (`state_file.dart:61`, `entry.dart:277`); `createTempSync` (`gh_command.dart:27`,
  `probe_context.dart:133`); `resolveSymbolicLinksSync` (`deps.dart:34,150,153`,
  `entry.dart:146,308`, `paths.dart:139`, `repo.dart:92`); `typeSync(followLinks: false)`
  (`repo.dart:78`, `entry.dart:313`); `listSync(followLinks: false)` (`secrets.dart:141`);
  `openWrite` sink (`claude_cli.dart:92`); `openSync` + `lockSync` (`locks.dart:21-38`);
  `chmod` via `ws.shell.run` (`entry.dart:201`); a create+delete writability probe
  (`paths.dart:173-178`); recursive deletes (`entry.dart:182`, `feature.dart:323,818`,
  `run_chain.dart:2274`, `gh_command.dart:35`, `probe_context.dart:204`).
- Sites that catch fs exceptions: `run_chain.dart:534`, `paths.dart:177`, `secrets.dart:98`
  (rethrows `GateError('cannot read <path> for the secret scan: <message>')`),
  `locks.dart:25`, `config.dart:22` (`PathNotFoundException` from `TrustedRoot.read`,
  `trusted_root.dart:32`).
- `Directory.current` and `Link(` are never used. Everything is sync but the transcript sink.
- `package:file` is not a dependency (only transitive in the Flutter workspace).

### Time today

- `DateTime.now()` remains at `ledger.dart:72` (`ts`), `locks.dart:34` (`started`),
  `state_file.dart:56` (quarantine suffix), `entry.dart:492` (`InProgress.refresh` in the
  status `onWrite`), `agentctl.dart:138` (`now` for `newSpec`/`progress`) and `:219`
  (`renderStatus`), `tracking.dart:222`, `feature.dart:486`, `deps.dart:217`
  (`setLastModifiedSync(now)`). Every written timestamp is `.toUtc().toIso8601String()`.
- `Clock` (`workspace/domain/clock.dart`), `SystemClock` (`@LazySingleton(as: Clock)`,
  `const`), `FakeClock` and `FunctionClock` in `test/support/`, `MockClock` in
  `test/support/mocks.dart`. `StatusFile`, `InfraRetry`, `IoProcessControl`, `ClaudeCli` and
  `ChainRun` already take one.

### State files today

- Ledger rows: `Ledger.append` (`ledger.dart:70-73`) writes compact
  `jsonEncode({'ts': …, ...record})` through `appendLine`. 19 kinds, 21 shapes — the full
  table is in [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]]. Writers:
  `run_chain.dart:459,466,550,856-870,1124,1873,2122,2409,2538,2749,3091,3289,3301,3323,3363,3580,3625,3671`,
  `retry.dart:152` and `repo.dart:234` (through `record:` callbacks wired at
  `entry.dart:500,529`), `secrets.dart:182`.
- Readers: `run_stats.dart` (`runTimes`, `Launch`/`launchesIn`, `gateStatsIn`,
  `rulingsIn`, `maxPassedRung`), `run_notes.dart` (`failuresIn`, `chainRunNote`,
  `haltTelemetry`), `pr_body.dart:61-68,110-111,187-253`, `run_chain.dart:823-874`
  (`reconcileLedger`), `:2369`, `:3066-3068`, `:3499`, `:3647`, `:3824`. The ledger file is
  copied verbatim into `docs/specs/<topic>/runs/assets/` (`run_chain.dart:2283-2286`,
  `feature.dart:855`) — why its bytes matter. `chain-totals.jsonl` (`run_chain.dart:2239`,
  `:3514-3536`) is a separate file with no `ts` and stays a map.
- `InProgress` (`ledger.dart:113-192`): keys `chain, key, role, rung, attempt, session,
  model, effort, [savedAt]`; `_markGatePhase` (`run_chain.dart:3697`) writes one without
  `savedAt`. `HaltRecord` (`halt_memory.dart:16-79`): nine keys always, two bools; no direct
  unit test. `StatusFile` (`status.dart:13-80`): a `LinkedHashMap` whose key order is
  history-dependent (D14); `renderStatus` reads `state, pid, last_event, until, chain, key,
  role, model, since`. `RunLock` (`locks.dart:20-39`): `{"pid":…,"started":…}` through the
  locked `RandomAccessFile`, no newline; `_holder` reads `pid` for the error text.
- Tests: `state_file_test.dart` (131, `writeAtomic`/`readJson`/`InProgress`),
  `lock_test.dart` (120, a subprocess holder in `test/_hold_lock.dart`),
  `supervision_test.dart` `status file` group (map equality, order-blind),
  `run_notes_test.dart` (512, hand-written ledger fixtures), `orchestrator_units_test.dart`
  `ledger` group, `run_chain_test.dart` (6089, many `ledger.read()` map assertions; the halt
  memory group at `:5132`). None compares raw bytes.

### Config today

- `config.dart` (405 lines, allowlisted): `BoardStatus`, `_statusKeys`, `_fieldKeys`,
  `BoardConfig`, `AgentctlConfig.load` (every key required, `'$_configPath: missing
  $dotted'`), `Budgets` (18 optional int keys, `system_prompt`), `RoleRungs`,
  `LadderConfig.load` (`_rungs`, `_rungMap`, `_roles`), `ForbidRule.load`. Every loader
  re-reads and re-parses the file. The fifteen error texts are listed in
  [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]].
- Callers: `agentctl.dart:151-158,236,251,275,291,306,326,357,377`; `entry.dart:348-360`
  (`RunConfig`, `loadRunConfig(ws, root)`), `:487,530`; `plan_check.dart:27,41,490`;
  `orchestrator_gates.dart:133-160` (a `--config` *file* path, `'forbid_global unreadable:
  …'`); `briefs.dart:327`; `gate_runner.dart` (`const Budgets()`); `BoardConfig`/`BoardStatus`
  in `board_repository.dart`, `board_repository_interface.dart:1` (a domain file importing
  legacy `config.dart`), `lifecycle`, `stack`, `feature`, `milestones`, `test/support/fake_board.dart`.
- Tests: `config_test.dart` (465, 24 cases, temp dir + `Workspace`), `trusted_root_test.dart`
  `config.yaml` group (`loadRunConfig`, the reader), `check_gate_test.dart` (`forbid_global`
  through `check`), `plan_format2_test.dart` (`Budgets(briefTokens:)`).

### Toolkit and rules

- `freezed`, `json_serializable`, `fpdart`, `get_it`, `injectable`, `mocktail` are
  dependencies; no `build.yaml`; `StreamEvent` is a `@freezed sealed class` with a hand-written
  `fromLine`. Codegen: `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the
  repo root; generated files are committed.
- `constructionIssues` (`core/layout/construction_rules.dart`) exempts generated files,
  `core/di/`, `*/data/`, `lib/agentctl.dart`, `entry.dart`; `lineCapIssues` fails a stale
  allowlist entry (`line_cap.dart`); `importIssues` forbids a non-domain import across areas,
  so a `const IoFileStore()` default can only appear in `workspace/` or legacy files (D5).
- Short exemplars: `test/workspace/data/system_clock_test.dart` (30, container case),
  `test/state_file_test.dart` (131, temp dir), `test/lock_test.dart` (120, subprocess
  holder), `test/core/layout/construction_rules_test.dart` (82), `test/core/failure_test.dart`
  (79), `test/github/data/models/github_dtos_test.dart` (91), `test/agents/data/models/stream_event_test.dart`
  (107), `test/gates/data/run_sh_launcher_test.dart` (91).
- Direct test importers of each lib file (for `verify:`) are in the step files; the big
  ones (`run_chain_test` 6089, `orchestrator_units_test` 1919, `workflow_git_test` 749,
  `trusted_root_test` 551, `check_gate_test` 651, `github_cli_test` 834) run at check only.

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-file_store/` | `FileStore`, `IoFileStore` (five slices), `MemoryFileStore`, `Workspace` and the state-file helpers on the store, the direct-io rule | tool/agentctl |
| 02 | `chains/02-io_callers/` | Every direct `dart:io` file site on the store, file by file | tool/agentctl |
| 03 | `chains/03-clock_locks/` | `LockStore`, `RunLock` on it, the remaining `DateTime.now()` on `Clock` | tool/agentctl |
| 04 | `chains/04-ledger_rows/` | `LedgerRow`, `Ledger.record/rows`, writers, readers, `InProgress`/`HaltRecord`/`StatusRecord` freezed | tool/agentctl |
| 05 | `chains/05-config/` | Config entities and parsers, `ConfigRepository`, callers, shims gone, the structure test applies the direct-io rule | tool/agentctl |

- [[specs/agentctl_filesys/chains/01-file_store/01-01-file_store_read|01-01]] FileStore: read, bytes, exists, write
- [[specs/agentctl_filesys/chains/01-file_store/01-02-file_store_write|01-02]] FileStore: writeAtomic, append, delete, createDir
- [[specs/agentctl_filesys/chains/01-file_store/01-03-file_store_entries|01-03]] FileStore: type, list, stat, setModified
- [[specs/agentctl_filesys/chains/01-file_store/01-04-file_store_moves|01-04]] FileStore: rename, copy, resolveLinks, createTemp
- [[specs/agentctl_filesys/chains/01-file_store/01-05-file_store_sink|01-05]] FileStore: openAppend and LineSink
- [[specs/agentctl_filesys/chains/01-file_store/01-06-memory_file_store|01-06]] MemoryFileStore
- [[specs/agentctl_filesys/chains/01-file_store/01-07-workspace_on_store|01-07]] Workspace and the state-file helpers on the store
- [[specs/agentctl_filesys/chains/01-file_store/01-08-direct_io_rule|01-08]] Direct-io rule
- [[specs/agentctl_filesys/chains/02-io_callers/02-01-state_dir|02-01]] Ledger, StatePaths and halt memory on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-02-entry_tooling|02-02]] Entry: tooling snapshot and the gate binary on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-03-entry_sandbox|02-03]] Entry: trusted binary, sandbox layout and settings on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-04-feature_start|02-04]] Feature start on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-05-feature_finish|02-05]] Feature finish and env check on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-06-chain_run_files|02-06]] ChainRun's files on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-07-repo_secrets|02-07]] Repo and the secret scan on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-08-sdk_files|02-08]] SDK manifest, native assets and agent settings on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-09-deps_files|02-09]] Deps on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-10-gates_green|02-10]] Orchestrator gates and green on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-11-polish_docs_bench|02-11]] Polish, docs check and bench on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-12-transcript_sink|02-12]] The transcript through the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-13-motion_probe_gh|02-13]] Motion check and probe context on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-14-cache_report|02-14]] Gate cache and gate reports on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-15-specs_estimates|02-15]] Spec loading and estimates on the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-16-gh_input|02-16]] gh input through the store
- [[specs/agentctl_filesys/chains/02-io_callers/02-17-fs_failures|02-17]] Folded failures keep their text
- [[specs/agentctl_filesys/chains/03-clock_locks/03-01-lock_store|03-01]] LockStore, IoLockStore and LockRecord
- [[specs/agentctl_filesys/chains/03-clock_locks/03-02-run_lock_on_store|03-02]] RunLock on the lock store
- [[specs/agentctl_filesys/chains/03-clock_locks/03-03-state_clock|03-03]] Ledger, quarantine and the status heartbeat on Clock
- [[specs/agentctl_filesys/chains/03-clock_locks/03-04-entry_points_clock|03-04]] agentctl.dart and the feature lifecycle on Clock
- [[specs/agentctl_filesys/chains/03-clock_locks/03-05-tracking_deps_clock|03-05]] Tracking and deps on Clock
- [[specs/agentctl_filesys/chains/03-clock_locks/03-06-clock_sites|03-06]] Every stamp reads the clock
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-01-rows_lifecycle|04-01]] LedgerRow: run, launch, sleep, watchdog, override, pass, no_progress
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-02-rows_agents_gates|04-02]] LedgerRow: agent, gate, halt, review and retry rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-03-rows_from_json|04-03]] LedgerRow.fromJson
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-04-ledger_record|04-04]] Ledger.record and rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-05-chain_run_rows_launch|04-05]] ChainRun's run and launch rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-06-chain_run_rows_gates|04-06]] ChainRun's gate, halt and review rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-07-retry_rows|04-07]] Retry rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-08-repo_secrets_rows|04-08]] Reverted and redacted rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-09-stats_readers|04-09]] Run stats and PR body on rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-10-notes_chain_readers|04-10]] Run notes and ChainRun on rows
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-11-ledger_append_gone|04-11]] Delete Ledger.append
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-12-in_progress_freezed|04-12]] InProgress freezed
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-13-halt_record_freezed|04-13]] HaltRecord freezed
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-14-status_record|04-14]] StatusRecord
- [[specs/agentctl_filesys/chains/04-ledger_rows/04-15-status_file_record|04-15]] StatusFile on StatusRecord
- [[specs/agentctl_filesys/chains/05-config/05-01-board_config_entity|05-01]] BoardConfig and BoardStatus entities
- [[specs/agentctl_filesys/chains/05-config/05-02-budgets_entity|05-02]] Budgets entity and parser
- [[specs/agentctl_filesys/chains/05-config/05-03-ladder_entity|05-03]] LadderConfig entity and parser
- [[specs/agentctl_filesys/chains/05-config/05-04-forbid_rule_entity|05-04]] ForbidRule entity and parser
- [[specs/agentctl_filesys/chains/05-config/05-05-agentctl_config_entity|05-05]] AgentctlConfig entity and parser
- [[specs/agentctl_filesys/chains/05-config/05-06-config_repository|05-06]] ConfigRepository
- [[specs/agentctl_filesys/chains/05-config/05-07-run_config_on_repository|05-07]] The run, the check gate and plan-check on the repository
- [[specs/agentctl_filesys/chains/05-config/05-08-commands_on_repository|05-08]] agentctl.dart and briefs on the repository
- [[specs/agentctl_filesys/chains/05-config/05-09-config_shims_gone|05-09]] Delete the Budgets, LadderConfig and AgentctlConfig shims
- [[specs/agentctl_filesys/chains/05-config/05-10-config_reader_gone|05-10]] Delete ConfigReader; TrustedRoot on the store
- [[specs/agentctl_filesys/chains/05-config/05-11-structure_direct_io|05-11]] Structure test applies the direct-io rule
