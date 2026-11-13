---
tags:
  - spec-note
topic: edit_agentctl
kind: rule
---
# Agentctl gate

How the gates test a package that does not depend on the Flutter SDK (today only `tool/agentctl`):
`dart test --reporter json` instead of `flutter test`, same JSON protocol, so `TestRun.hits` and
the per-case verdicts work unchanged; analysis with infos fatal, as `just agentctl-test` does.

Where it lives: `tool/agentctl/lib/src/flutter_tests.dart` (runner choice),
`commands/polish.dart`, `commands/orchestrator_gates.dart` (check, quick, chain gate).

## Facts

- Red and green run the step's named test files. Polish `--verify`, check's fallback run and the
  quick gate run the **named and touched** test files (`*_test.dart` under `<pkg>/test/` changed
  since the step's base, plus `tests:`), never the whole suite: it takes about 9 minutes.
- The chain gate runs `dart analyze --fatal-infos` and the full `dart test` in `tool/agentctl`
  once, only when the chain changed a path under it; its failure gets the per-package fixer.
- Diff coverage stays `packages/` and `apps/` only (`agentctl_test_pyramid` adds agentctl's).
- Polish skips `tool/check_import_boundaries.sh` for a directory outside `packages/` and `apps/`
  (`agentctl_foundation` extends the script).
- Flutter packages keep running their whole package at polish `--verify`.

## Decisions

D12, D13, D14, D15.
