---
id: 03-03
title: "Ledger, quarantine and the status heartbeat on Clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D18]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/ledger.dart
  - tool/agentctl/lib/src/orchestrator/state_file.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/state_file_test.dart test/lock_test.dart test/secrets_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(']
commit: "refactor(agentctl): ledger, quarantine and status heartbeat on Clock"
---
# 03-03 · Ledger, quarantine and the status heartbeat on Clock

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/system_clock|SystemClock]] · [[specs/agentctl_filesys/notes/fake_clock|FakeClock]] · [[specs/agentctl_filesys/notes/in_progress|InProgress]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The ledger's `ts`, the quarantine suffix and the `current.json` heartbeat read the injected clock (A8).

## Do

- `Ledger(this.path, {this.files = const IoFileStore(), this.clock = const SystemClock()})`; `append` stamps `clock.now().toUtc().toIso8601String()`.
- `readJson(path, parse, {log, files, Clock clock = const SystemClock()})`: the quarantine stamp is `clock.now().microsecondsSinceEpoch`; the `-n` collision loop stays. `InProgress.load/refresh` pass `clock:` through.
- `entry.dart`: the `StatusFile` and `Ledger` are built before `configureDependencies(getIt)` today — move the configure call above them, then the `StatusFile` gets `clock: getIt<Clock>()` and its `onWrite` calls `InProgress.refresh(paths.inProgress, clock.now(), files: ws.files)`; the `Ledger` built there gets `clock:` too.
- Tests that pin a `ts` or a quarantine name may pass a `FakeClock` (setup only).

## Don't

- Don't change the timestamp format or where `ts` sits in the line.
- Don't touch `agentctl.dart`, `tracking.dart`, `feature.dart`, `deps.dart` (03-04, 03-05).
