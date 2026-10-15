---
tags:
  - spec-note
topic: agentctl_filesys
kind: rule
---
# Byte identity

Every file agentctl writes stays byte for byte what it writes today — except `status.json`.

## Facts

- Ledger lines: compact `jsonEncode`, `ts` first, then `kind`, then the keys in the table of
  [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]]; conditional keys only when present;
  a reconciled agent row writes `cost_usd` as `0`; a normal one writes `status` even when
  null. `\n` after each line.
- `current.json`, `halt-NN.json`, `run.lock`, review/bench/disputes files: compact
  `jsonEncode`, no trailing newline, today's key order.
- `status.json`: fixed order `pid, since, chain, key, role, model, state, until, last_event`,
  nulls omitted (D14) — read only by `agentctl status`, machine-local, never committed.
- Timestamps: `.toUtc().toIso8601String()` everywhere (six fractional digits from the real
  clock, three from a `DateTime.utc(...)` fake).
- The pin: a test per shape asserting `jsonEncode(x.toJson())` against a literal string; the
  literals in the step files are derived from today's map literals.

## Decisions

D14, D22.
