---
tags:
  - spec-note
topic: agentctl_finish
kind: component
---
# migrate-notes

`agentctl migrate-notes <topic> [--force]`: converts one finished old-format spec in place into
behaviour and decision notes.

- Gate function: `migrateNotes` in `tool/agentctl/lib/src/plan/presentation/migrate_notes.dart`;
  command: `MigrateNotesCommand` in `lib/src/plan/presentation/commands/migrate_notes_command.dart`.
- Order: not-a-spec check (A9) → merged-PR guard unless `--force` (A8) → `noteMigration`;
  conflicts refuse (A7) → write → note rules (A10).
- Refusals throw `GateError`, so the CLI prints `{"gate":"migrate-notes","ok":false,"error":…}`
  and exits 2.
- Result: `GateResult('migrate-notes', ok:, summary:, data: {'changed': [...], 'issues': [...], 'other_issues': n})`;
  exit 0 when `ok`, else 1. Summary: `<n> file(s) changed` or, with nothing changed,
  `nothing to migrate`; followed by `, <k> note issue(s)` when not ok
  (`nothing to migrate, 3 note issue(s)`).

## Decisions

D2, D11, D12, D16.
