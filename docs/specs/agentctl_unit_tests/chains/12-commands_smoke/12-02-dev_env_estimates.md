---
id: 12-02
title: "dev-env and estimates"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D5, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/feature/presentation/commands/dev_env_command_test.dart
    cases:
      - "dev-env writes .env.dev from .env.example and says dummy values, no secrets (A18)"
      - "dev-env leaves an existing .env.dev alone and is ok (A18)"
      - "dev-env without a .env.example is not ok: not written, no .env.example (A18)"
  - file: tool/agentctl/test/reporting/presentation/commands/estimates_command_test.dart
    cases:
      - "estimates without a board config plans with 10 steps a day (A18)"
      - "estimates with a board config plans with its steps_per_day (A18)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature/presentation/commands/dev_env_command_test.dart test/reporting/presentation/commands/estimates_command_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for dev-env and estimates"
---
# 12-02 · dev-env and estimates

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The two commands whose result depends on the workspace are pinned in-process (A18).

## Do

- As 12-01: register a memory `Workspace` in `GetIt.instance`, dispatch with AgentctlRunner,
  reset in `tearDown`; read the result JSON's `ok` and `summary`.
- dev-env: seed `<envDir>/.env.example` (`envDir` from `lib/src/feature/domain/local_env.dart`)
  and, for case 2, `<envDir>/.env.dev`; assert the summary texts in `dev_env_command.dart`.
- estimates: register a `ConfigRepositoryInterface` whose `board()` is `Right(null)` or a
  `BoardConfig` with `stepsPerDay: 12`; seed no finished features, so the result shows only the
  configured rate (read `estimates()` in `lib/src/estimates.dart` for where it appears).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
