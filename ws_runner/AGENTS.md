# ws_runner — agent guide

The workspace task runner: a pure Dart package (`resolution: workspace`, no Flutter) behind
`dart run tool/ws_runner/bin/ws.dart test` (the justfile's `WS`). Its tests run with `dart test`.

## Layout

Barrel `lib/ws_runner.dart`; sources under `lib/src/`, tests under `test/` mirror them:
`workspace/` (the member model from the root `pubspec.yaml`), `scheduler/` (job pool, budget),
`timings/` (`TimingStore`, shards), `coverage/` (lcov merge), `process/` (`ProcessRunner`, the only
seam to processes), `commands/test_command.dart`.

## Commands

`just test` (`J=`, `SHARDS=`/`SHARD=`, `COVERAGE=1`, `VERBOSE=1`), `just test-timings`.

## Decisions

- D3: jobs default from the cores; each package gets the leftover as `--concurrency`.
- D4: the output and the `ALL TESTS PASSED` / `TESTS FAILED` tail are the old `just test`'s; agents read them.
- D5: times go to `.dart_tool/ws_runner/timings.json` each run; `just test-timings` records the committed `tool/ws_runner/timings.json`.
- D6: shards split packages by committed time, longest first, to balance.
