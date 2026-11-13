---
id: 10-03
title: "InProgress.load callers pass their clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/ladder.dart
  - tool/agentctl/lib/src/chain/presentation/phases/check_phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/polish_phase.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/ladder_test.dart test/chain/presentation/phases/check_phase_test.dart test/chain/presentation/phases/polish_phase_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): in-progress readers pass their clock"
---
# 10-03 · InProgress.load callers pass their clock

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Three of the five `InProgress.load` callers pass the clock they hold.

## Do

- `ladder.dart`: `clock: agents.clock`; `check_phase.dart` and `polish_phase.dart`: `clock: support.clock`.

## Don't

- Don't change anything else in these files.
