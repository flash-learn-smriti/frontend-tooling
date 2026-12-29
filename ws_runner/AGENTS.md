# ws_runner — agent guide

The workspace task runner: a pure Dart package (`resolution: workspace`, no Flutter) behind
`tool/ws_runner/ws.sh test` (the justfile's `WS`; on Windows its twin `ws.ps1`). Its tests run with `dart test`.

It knows no host repo: everything a host-specific rule or command needs comes from the host's
`tooling.yaml` (`HostConfig`, `lib/src/host/`). The host root is `--root`, else `$WS_ROOT`, else the
nearest ancestor of the cwd holding `.git`; ws_runner may live anywhere. A rule whose setting is
absent checks nothing (its id still exists), and `lint.disabled` switches rules off by id. Tests use
the fixture host in `test/support/fixture_host.dart`, never the repo they live in.

## Layout

Barrel `lib/ws_runner.dart`; sources under `lib/src/`, tests under `test/` mirror them:
`workspace/` (the member model from the root `pubspec.yaml`), `scheduler/` (job pool, budget),
`timings/` (`TimingStore`, shards), `coverage/` (lcov merge), `process/` (`ProcessRunner`, the only
seam to processes), `lint/` (the `LintRule` interface, `LintEngine` with `lint-allow`, one
`<name>_rule.dart` per rule, plus `claude_symlink_check.dart`, a filesystem check run as its own lint job), `commands/` (one file per subcommand), `quality/` (one `check…(QualityContext)` per `ws quality` rule, registered in `quality_command.dart`), `agents/` (the package AGENTS.md generated blocks:
barrel, deps, map, and the design widget index).

## Commands

`just test` (`J=`, `ws test --concurrency`, `SHARDS=`/`SHARD=`, `COVERAGE=1`, `VERBOSE=1`), `just test-timings`, `just lint`,
`ws agents-sync [--check] [--file <dir>]` (rewrites the generated blocks; `--check` fails on drift;
`just agents-sync`, which `polish` runs),
`ws env-defines --env <name>` (`secrets:` in `tooling.yaml`: runs `secretspec export -P <name>` in the root and writes `<out_dir>/<name>.json`, mode 600, for `flutter --dart-define-from-file`; prints the path only),
`ws lint --file <path|dir>` (custom rules only; what the hooks and `polish` run),
`ws lint --changes-only --base <ref> [--step <file>]` (change rules only; agentctl's `check`),
`ws quality [--file <path|dir>] [--rules <ids>] [--evidence <json>]` (code metrics; rules, evidence format and exit codes in `../README.md#quality-reference`; a file silences one rule with `// quality-ignore: <rule-id> — <reason>`, validated and stale-checked by `quality/quality_ignore*.dart`, the same text checked by the `smriti/quality-ignore` lint rule),
`ws boundary-report` (per member, how many test files are boundary (`test/boundary/`), inner (import their own `src/`) or other; report-only, run by the host's `just lint`),
`ws analytics-sync [--dry-run]` (`just analytics-sync`: the catalogue to PostHog through `posthog-cli`,
then the frozen lock, both named under `analytics:`; needs the network, so never inside the agent sandbox).

## Decisions

- D3: `ws test` sizes jobs and per-package `--concurrency` together (`testBudget`): one job costs `jobBaseGiB` + concurrency × `testerGiB`, and the default takes the most jobs (from usable cores / 2), then the most concurrency up to `maxDefaultConcurrency` (at least 2 while jobs > 1), that fit the usable memory: available now less `availableReserveGiB` when known, else total less `reservedMemoryGiB`, else no cap (cores / 2 jobs at `cores ~/ jobs`). `probeMachine` reads usable cores (macOS: every `hw.perflevelN` but the last) and memory: macOS `hw.memsize` (total only), Linux `MemTotal`/`MemAvailable`, Windows `GlobalMemoryStatusEx` through FFI (available = the lesser of free RAM and free commit; Windows does not overcommit, so past the commit limit allocations fail). With available memory known, the scheduler's `admit` gate re-reads it before each package beyond the first and holds the package until one job's cost plus the reserve is free. `--jobs` keeps its count and shrinks concurrency to fit; `--concurrency` shrinks jobs; both win outright. `ws l10n` keeps `defaultJobs`.
- D3a: `ws codegen` runs one `dart run build_runner build --workspace` (build_runner orders the packages itself) from `codegen.cwd_member` of `tooling.yaml` when set, else from the host root, then formats the injectable outputs of every build_runner member. ponytail: hive_ce_generator's `forceWriteAsString` writes relative to the process cwd, so only the one cwd member's force-written files land in place; a second build from a member directory would rewrite outputs the workspace build owns and make the next workspace build start cold.
- D4: the output and the `ALL TESTS PASSED` / `TESTS FAILED` tail are the old `just test`'s; agents read them.
- D5: times go to `.dart_tool/ws_runner/timings.json` each run; `just test-timings` records the committed file `timings:` names in `tooling.yaml`.
- D6: shards split packages by committed time, longest first, to balance.
- D7: a new rule is a `LintRule` added to `defaultLintRules`; its id and guide anchor are its
  contract (`docs/guides/code_style.md#Custom lint rules`); its `covers` keywords name the lessons it retires. A rule that follows other files sets `crossFile`, so
  `--file` still sees the workspace; it narrows what it can report with `reportsOn`/`mayReport`
  (necessary conditions only), which decide whether `--file` reads the workspace.
- D8: a rule that compares a change with its base is a `ChangeRule` in `defaultChangeRules`; it
  reads a `ChangeSet` (`readChangeSet`: `git diff -M -U0 <base>` plus untracked files), never git
  itself. `ws lint` runs them when a base resolves (`--base`, `LINT_BASE`, `origin/dev`); `--file`
  never does.
- D9: `ws test` compiles per bundle, not per file (`--no-bundle` opts out). `planBundles` (`lib/src/testing/test_bundles.dart`) generates `.ws_bundle_<i>.dart` entrypoints per package, `parts` = the package's `--concurrency`, balanced by file size, each calling its members' `main` inside a `group` named by the file path (so failing test names carry it; the failure tail prints a re-run hint per file). Flutter bundles sit in the nearest `flutter_test_config.dart` directory so the same config applies; a file using `goldenTest`/`matchesGoldenFile` bundles in its own directory, since golden paths resolve against the entrypoint. A file runs standalone when it has a library-level `@TestOn`/`@Skip`/`@OnPlatform`/`@Retry`, `@Tags(['isolated'])` (a host declares `isolated` under `tags:` in each package's `dart_test.yaml` that uses it), no sync no-required-argument `main`, or fails to parse; library `@Tags`/`@Timeout` become the group's. Files in one bundle share an isolate, so they must not leak global state. Bundles are deleted after each run and are lint-invisible (`isGeneratedDart`).
