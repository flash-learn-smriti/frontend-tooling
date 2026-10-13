---
id: 07-09
title: "Delete the transitional orThrow"
packages: [tool/agentctl]
tdd: none
decisions: [D8]
read: []
files:
  - tool/agentctl/lib/src/core/failure_bridge.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/failure_bridge_test.dart"
forbid: ['\bprint\(', 'LegacyOrThrow']
commit: "refactor(agentctl): delete the transitional orThrow"
---
# 07-09 · Delete the transitional orThrow

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]].

## Goal

Only the `Either` form of `orThrow` is left ([[specs/agentctl_repo/notes/additive_migration|additive migration]]).

## Do

- Delete the `LegacyOrThrow` extension from `lib/src/core/failure_bridge.dart` and the test file `test/core/legacy_or_throw_test.dart`.
- If `dart analyze` then reports an `orThrow` on a non-`Either` future, that call was folded by mistake in chain 04: this step may not fix it; halt and report the file.

## Don't

- Don't touch any other test or lib file.
