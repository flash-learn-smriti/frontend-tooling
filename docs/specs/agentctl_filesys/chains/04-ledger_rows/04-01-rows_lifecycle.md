---
id: 04-01
title: "LedgerRow: run, launch, sleep, watchdog, override, pass, no_progress"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D13, D20, D22, D28, D29]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/ledger_row.dart
  - tool/agentctl/lib/src/chain/domain/entities/usage.dart
  - tool/agentctl/lib/src/orchestrator/ledger.dart
stubs: |
  // tool/agentctl/lib/src/chain/domain/entities/usage.dart — today's Usage class moved, plus:
  @override bool operator ==(Object other) => throw UnimplementedError('tdd-stub');
  @override int get hashCode => throw UnimplementedError('tdd-stub');
  // tool/agentctl/lib/src/chain/domain/entities/ledger_row.dart — freezed sealed union, this step's ten cases; every case has `DateTime? ts` first
  @Freezed(fromJson: false, toJson: false) sealed class LedgerRow with _$LedgerRow {
    const LedgerRow._();
    const factory LedgerRow.runStart({DateTime? ts}) = RunStartRow;
    const factory LedgerRow.runEnd({DateTime? ts, int? exit}) = RunEndRow;
    const factory LedgerRow.interrupted({DateTime? ts, required String key}) = InterruptedRow;
    const factory LedgerRow.launch({DateTime? ts, required String key, required String role, required int rung, required int attempt, required String model, required String effort, required String session, required String launch}) = LaunchRow;
    const factory LedgerRow.watchdog({DateTime? ts, required String key, required String role, required String limit, required String session}) = WatchdogRow;
    const factory LedgerRow.gateWatchdog({DateTime? ts, required String key, required String gate, required int seconds}) = GateWatchdogRow;
    const factory LedgerRow.sleep({DateTime? ts, required String key, required int seconds}) = SleepRow;
    const factory LedgerRow.override({DateTime? ts, required String key, required String reason}) = OverrideRow;
    const factory LedgerRow.pass({DateTime? ts, required String key, required int rung, String? lastFailure}) = PassRow;
    const factory LedgerRow.noProgress({DateTime? ts, required String key, required int rung, required String fingerprint, required String action}) = NoProgressRow;
    /// Today's map literal for this row, `kind` first, never `ts`.
    Map<String, Object?> toJson() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/domain/entities/ledger_row_lifecycle_test.dart
    cases:
      - "run_start encodes as kind only and run_end writes exit only when given (A6)"
      - "launch, interrupted, sleep and override encode their keys in order (A6)"
      - "two Usages with the same four counts are equal and hash alike (A10)"
      - "watchdog and gateWatchdog both carry kind watchdog with their own shapes (A6)"
      - "pass writes last_failure only when there was one (A6)"
      - "no_progress encodes key, rung, fingerprint, action (A6)"
passes_at_red: []
exemplar: tool/agentctl/test/agents/data/models/stream_event_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/ledger_row_lifecycle_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): LedgerRow lifecycle cases"
---
# 04-01 · LedgerRow: run, launch, sleep, watchdog, override, pass, no_progress

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

Ten of the ledger's row shapes are typed and encode byte for byte as today's map literals (A6).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.57.0` → `0.58.0` (first step of this chain; no later step of the chain bumps it).
- Move `Usage` to `usage.dart` and give it `==`/`hashCode` over its four counts (freezed rows compare `usage` by value); `ledger.dart` gets `export '../chain/domain/entities/usage.dart';` and `export '../chain/domain/entities/ledger_row.dart';` so every importer keeps compiling. The generated freezed part of `ledger_row.dart` is committed.
- `toJson` is a `switch (this)` over the cases, each returning the literal of the note's table: e.g. `RunEndRow(:final exit) => {'kind': 'run_end', if (exit != null) 'exit': exit}`, `GateWatchdogRow` → `{'kind': 'watchdog', 'key': key, 'limit': 'gate', 'gate': gate, 'seconds': seconds}`.
- Each test asserts `jsonEncode(row.toJson())` against a literal string; derive the literal from the map at the writer site named in the plan's **State files today** (`run_chain.dart` lines there), e.g. `'{"kind":"pass","key":"01-02/green","rung":2}'`.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after writing the annotation, before your self-check.

## Don't

- Don't write `ts` in `toJson`, and don't add json_serializable (`fromJson` is 04-03, hand-written).
- Don't touch any writer or reader yet.
