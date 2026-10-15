---
id: 04-03
title: "LedgerRow.fromJson"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D13]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/ledger_row.dart
  - tool/agentctl/lib/src/chain/domain/entities/ledger_row_from_json.dart
  - tool/agentctl/lib/src/chain/domain/entities/ledger_row_json.dart
stubs: |
  // added to LedgerRow
  const factory LedgerRow.unknown({DateTime? ts, required Map<String, Object?> raw}) = UnknownRow;
  /// A decoded ledger line; `ts` parsed when present; a missing or unknown `kind` is `unknown`.
  factory LedgerRow.fromJson(Map<String, Object?> json) => _rowFromJson(json); // delegates to the part
  // part 'ledger_row_from_json.dart': LedgerRow _rowFromJson(Map<String, Object?> json) => throw UnimplementedError('tdd-stub');
  String get kind => throw UnimplementedError('tdd-stub'); // the `kind` toJson writes; unknown: raw['kind'] as a string or ''
tests:
  - file: tool/agentctl/test/chain/domain/entities/ledger_row_from_json_test.dart
    cases:
      - "every lifecycle row round-trips through toJson and fromJson with ts parsed (A10)"
      - "a normal and a reconciled agent row round-trip, reconciled when the line has no turns key (A10)"
      - "gate rows with and without the optional keys round-trip (A10)"
      - "halt, ruling, verdict, deferred, lesson_dropped, retry, reverted and redacted round-trip (A10)"
      - "a missing or unknown kind yields unknown with the raw map minus ts, and encodes back to the same line (A10)"
      - "a row missing fields reads defaults instead of throwing: empty strings, zero ints, false bools, const Usage (A10)"
passes_at_red: []
exemplar: tool/agentctl/test/agents/data/models/stream_event_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/ledger_row_from_json_test.dart test/structure_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): LedgerRow.fromJson"
---
# 04-03 · LedgerRow.fromJson

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/agent_row|AgentRow]].

## Goal

A ledger written by today's orchestrator, old lines included, reads back into typed rows without a throw (A10).

## Do

- `_rowFromJson` and the helpers live in `part 'ledger_row_from_json.dart'` (line cap); `fromJson`: `ts = DateTime.tryParse('${json['ts']}')`; `switch (json['kind'])` over the 19 kinds; `watchdog` picks `gateWatchdog` when `limit == 'gate'`; `agent` is `reconciled` when `!json.containsKey('turns')`; anything else (including a non-string `kind`) is `unknown(ts: ts, raw: {...json}..remove('ts'))`.
- Leniency helpers (private top-level functions): `_s(j, k)` → `'${j[k]}'` or `''` when absent; `_i(j, k)` → `j[k] is num ? (j[k] as num).toInt() : 0`; `_b(j, k)` → `j[k] == true`; `_d(j, k)` → `j[k] is num ? … : 0`; nullable fields (`status`, `lastFailure`, `exit`, `packagesRun`, `packagesCached`) read `j[k] as String?` / `j[k] is num ? … : null`, never `_s`/`_i`; `usage` via `Usage.fromJson` when a map else `const Usage()`; `tools` via `Map<String, int>` of the map's int values; lists via `[for (final x in list) '$x']`.
- `kind` getter: the string `toJson` writes (`'run_start'`, `'watchdog'` for both watchdog cases, …); for `unknown` the raw `kind` stringified or `''`.
- `UnknownRow.toJson()` returns `raw` as given (its own `kind` key included).
- Re-run codegen and commit the generated part.

## Don't

- Don't throw on a malformed row: readers today skip only undecodable JSON; a decodable map always becomes a row.
