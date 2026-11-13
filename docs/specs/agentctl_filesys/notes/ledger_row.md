---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# LedgerRow

One line of a chain's ledger (`chain-NN.jsonl`), as a freezed sealed union with one case per
row shape. Hand-written `toJson` (today's key order, `kind` first, never `ts`) and
`fromJson` (lenient, unknown kind → `unknown`).

Where it lives: `tool/agentctl/lib/src/chain/domain/entities/ledger_row.dart`,
`@Freezed(fromJson: false, toJson: false) sealed class LedgerRow`, with `toJson` in the part
`ledger_row_json.dart` (an extension) and `fromJson`'s body in `ledger_row_from_json.dart`; `Usage` beside it in `usage.dart` (moved from
`orchestrator/ledger.dart`, which exports both).

## Facts

Every case has `DateTime? ts` first (read by `fromJson`, never written by `toJson`: the
`Ledger` stamps it). Keys below are the written order after `kind`; `[k]` is conditional.

| Case | `kind` | Fields → keys |
| --- | --- | --- |
| `runStart()` | `run_start` | — |
| `runEnd({int? exit})` | `run_end` | `[exit]` when non-null |
| `interrupted({String key})` | `interrupted` | `key` |
| `launch({key, role, int rung, int attempt, model, effort, session, launch})` | `launch` | `key, role, rung, attempt, model, effort, session, launch` |
| `agent({launch, key, role, int rung, int attempt, model, effort, session, subtype, String? status, int turns, int durationMs, Usage usage, double costUsd, int calls, int firstContext, int peakContext, Map<String,int> tools, List<String> denials, bool reconciled = false})` | `agent` | normal: `launch, key, role, rung, attempt, model, effort, session, subtype, status` (written even when null)`, turns, duration_ms, usage` (`Usage.toJson`)`, cost_usd, calls, context` (`{first, peak}`)`, [tools]` if non-empty`, [denials]` if non-empty. **reconciled:** `key, role, rung, attempt, model, effort, session, launch, subtype, usage, cost_usd` (the int `0`)`, calls` |
| `watchdog({key, role, limit, session})` | `watchdog` | `key, role, limit, session` |
| `gateWatchdog({key, gate, int seconds})` | `watchdog` | `key, limit` (`'gate'`)`, gate, seconds` |
| `sleep({key, int seconds})` | `sleep` | `key, seconds` |
| `gate({gate, String key, bool ok, int exit, summary, int seconds, int? packagesRun, int? packagesCached})` | `gate` | `gate, [key]` if non-empty`, ok, exit, summary, seconds, [packages_run], [packages_cached]` when non-null |
| `override({key, reason})` | `override` | `key, reason` |
| `pass({key, int rung, String? lastFailure})` | `pass` | `key, rung, [last_failure]` |
| `noProgress({key, int rung, fingerprint, action})` | `no_progress` | `key, rung, fingerprint, action` |
| `halt({where, reason, step, bool infra = false})` | `halt` | `where, reason, step, [infra]` only when true |
| `ruling({step, verdict})` | `ruling` | `step, verdict` |
| `verdict({stage, id, bool refuted, source})` | `verdict` | `stage, id, refuted, source` |
| `deferred({stage, id, reason})` | `deferred` | `stage, id, reason` |
| `lessonDropped({reason, Map<String,Object?> entry})` | `lesson_dropped` | `reason, entry` (the map as given) |
| `retry({what, int attempts, int seconds})` | `retry` | `what, attempts, seconds` |
| `reverted({List<String> paths})` | `reverted` | `paths` |
| `redacted({where, List<String> names})` | `redacted` | `where, names` |
| `unknown(Map<String,Object?> raw)` | as in `raw` | `raw` minus `ts`, as given |

- `fromJson`: `ts` = `DateTime.tryParse('${j['ts']}')`; strings via `'${j[k]}'` with `''`
  for a missing key, ints via `(j[k] as num?)?.toInt() ?? 0`, bools via `== true`; an
  `agent` row is `reconciled` when it has no `turns` key; `usage` via `Usage.fromJson`
  (`const Usage()` when absent); a missing or unknown `kind`, or a `kind` that is not a
  string, is `unknown(j)`.
- `Ledger.record(row)` writes `jsonEncode({'ts': clock.now().toUtc().toIso8601String(), ...row.toJson()})`
  through `append`; `rows()` parses lines with `fromJson`, skipping and counting the
  undecodable ones as `read()` does.
- `AgentRow` is the `agent` case's class name; `Ledger.agentRows` is `Iterable<AgentRow>` (the
  map-typed `agentRuns` goes in 04-11).

## Decisions

D11, D12, D13, D22, D29.
