---
id: 04-04
title: "Ledger.record and rows"
packages: [tool/agentctl]
tdd: strict
decisions: [D12, D13, D22]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/ledger.dart
stubs: |
  // added to Ledger (append(Map) and read() stay)
  void record(LedgerRow row) => throw UnimplementedError('tdd-stub');
  List<LedgerRow> rows() => throw UnimplementedError('tdd-stub');          // sets skippedLines like read()
  Iterable<AgentRow> get agentRows => throw UnimplementedError('tdd-stub'); // agentRuns (maps) stays until 04-11
tests:
  - file: tool/agentctl/test/orchestrator/ledger_test.dart
    cases:
      - "record writes ts from the clock first, then the row's keys, one compact line with a newline (A6)"
      - "rows reads back what record wrote as equal rows with ts set (A10)"
      - "rows skips a half-written last line and counts it in skippedLines (A10)"
      - "agentRows yields only agent rows and usage sums their usage (A10)"
      - "costUsd and sleptSeconds sum over rows written with record (A10)"
      - "a line of an unknown kind is kept as an unknown row (A10)"
passes_at_red: []
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/ledger_test.dart test/state_file_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(']
commit: "feat(agentctl): Ledger.record and rows"
---
# 04-04 · Ledger.record and rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/agent_row|AgentRow]] · [[specs/agentctl_filesys/notes/fake_clock|FakeClock]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

The ledger writes and reads typed rows beside its raw map API (A6, A10).

## Do

- `record(row)` → `appendLine(path, jsonEncode({'ts': clock.now().toUtc().toIso8601String(), ...row.toJson()}), files: files)` — the same line `append` writes for the same map.
- `rows()`: the loop of `read()` with `LedgerRow.fromJson` per decoded map (same skip-and-count on `FormatException`/`TypeError`); `agentRows` → `rows().whereType<AgentRow>()`; `usage`, `costUsd` and `sleptSeconds` fold over `agentRows`/rows (`SleepRow.seconds`); `agentRuns` (maps) is untouched.
- The byte test uses a `FakeClock` (`DateTime.utc(2026)` → `"2026-01-01T00:00:00.000Z"`) and a `MemoryFileStore` or temp dir, asserting the raw file text.

## Don't

- Don't delete or retype `append(Map)`, `read()` or `agentRuns` (04-11 deletes `append` and `agentRuns`; `read` stays).
- Don't change the line format: `ts` first, compact, `\n`.
