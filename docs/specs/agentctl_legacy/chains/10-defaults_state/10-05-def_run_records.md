---
id: 10-05
title: "RunRecords and the GitHub reporter pass their clock to readJson"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/report/github_reporter.dart
  - tool/agentctl/lib/src/chain/presentation/run/run_records.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/run_records_test.dart test/chain/presentation/report/github_reporter_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run records pass their clock"
---
# 10-05 · RunRecords and the GitHub reporter pass their clock to readJson

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Every `readJson` caller passes a clock, so 11-01 can drop the default.

## Do

- `github_reporter.dart`: `readJson(..., clock: clock)`.
- `run_records.dart`: `required this.clock` with `final Clock clock;`, passed to both `readJson` calls.
- Regenerate the container ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Tests: the ten `RunRecords(` constructions (8 files) pass the test's clock.

## Don't

- Don't change what a record holds.
