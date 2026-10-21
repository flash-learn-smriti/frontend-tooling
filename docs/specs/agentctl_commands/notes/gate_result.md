---
tags:
  - spec-note
topic: agentctl_commands
kind: entity
---
# GateResult

A gate's verdict, printed as one JSON line and written to the report file.

Where it lives: `lib/src/result.dart` (it stays there; `agentctl_modules` moves it), freezed in
01-06.

## Facts

- Fields: `gate` (positional), `ok`, `summary`, `data` (printed) and `details` (report file
  only). A `null` `data` or `details` becomes `{}`.
- `toJson({String? report})` is `{'gate', 'ok', 'summary', 'report': ?report, ...data}`.
  `writeReport` writes `{...toJson(), 'details': details}` with a two-space indent to
  `.agent/runs/<topic>/<name>.json` and returns that relative path.
- Freezed with `@Freezed(fromJson: false, toJson: false)` and the hand-written `toJson`, so its
  maps become unmodifiable. The only writer today is `polishVerify`
  (`lib/src/commands/polish.dart`: `failing_tests`, `dependent_errors`, `details.addAll`); it
  builds a copy with `copyWith` instead, appending the keys in today's order.
- `GateError` (same file) stays a plain exception.
- `GateOutcome` (the chain side's parsed JSON, `lib/src/orchestrator/gate_runner.dart`) is a
  different type and stays mutable: the ladder writes into its `json`.

## Decisions

D7
