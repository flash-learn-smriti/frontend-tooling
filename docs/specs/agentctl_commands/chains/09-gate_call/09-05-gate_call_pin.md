---
id: 09-05
title: "No gate argv literal left in the chain"
packages: [tool/agentctl]
tdd: characterize
decisions: [D24]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/gate_argv_test.dart
    cases:
      - "no chain presentation file writes a gate argv as a list literal (A8)"
      - "every chain presentation file that runs or climbs a gate imports GateCall (A8)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/gate_argv_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): pin that the chain builds every gate argv with GateCall"
---
# 09-05 · No gate argv literal left in the chain

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_call|GateCall]].

## Goal

A later change can't quietly reintroduce a hand-built gate argv in the chain (A8).

## Do

- `test/chain/presentation/gate_argv_test.dart` reads every `.dart` file under `lib/src/chain/presentation/` (not generated), strips comments with `stripComments` from `lib/src/dart_source.dart`.
- Literals: none matches `RegExp(r"\[\s*'(red|green|snap|polish|check|chain-gate|bench|quick|t)'\s*,")`.
- Imports: every file whose source contains `runGate(` or `gate:` inside a `climb(` call — except `gates/gate_runner.dart`, `agents/ladder.dart` and `agents/ladder_attempt.dart`, which pass argv through — imports `gates/domain/entities/gate_call.dart`.
- Both cases pass against the code as 09-04 left it.

## Don't

- No `lib/` file and no pubspec change.
