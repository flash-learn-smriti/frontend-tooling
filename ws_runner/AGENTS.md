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
`<name>_rule.dart` per rule, plus `claude_symlink_check.dart`, a filesystem check run as its own lint job), `commands/` (one file per subcommand), `agents/` (the package AGENTS.md generated blocks:
barrel, deps, map, and the design widget index).

## Commands

`just test` (`J=`, `SHARDS=`/`SHARD=`, `COVERAGE=1`, `VERBOSE=1`), `just test-timings`, `just lint`,
`ws agents-sync [--check] [--file <dir>]` (rewrites the generated blocks; `--check` fails on drift;
`just agents-sync`, which `polish` runs),
`ws lint --file <path|dir>` (custom rules only; what the hooks and `polish` run),
`ws lint --changes-only --base <ref> [--step <file>]` (change rules only; agentctl's `check`),
`ws analytics-sync [--dry-run]` (`just analytics-sync`: the catalogue to PostHog through `posthog-cli`,
then the frozen lock, both named under `analytics:`; needs the network, so never inside the agent sandbox).

## Decisions

- D3: jobs default from the cores; each package gets the leftover as `--concurrency`.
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
