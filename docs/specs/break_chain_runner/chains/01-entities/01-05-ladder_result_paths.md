---
id: 01-05
title: "LadderResult freezed, package paths moved"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14, D20]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/ladder_result.dart
  - tool/agentctl/lib/src/chain/domain/package_paths.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): LadderResult freezed, package paths moved"
---
# 01-05 · LadderResult freezed, package paths moved

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/ladder_result|LadderResult]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

[[specs/break_chain_runner/notes/ladder_result|LadderResult]] is freezed and `inAnyPackage` is a chain-domain function (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/domain/entities/ladder_result.dart`: the freezed `LadderResult` of the note; commit the generated freezed part. Construction sites in `run_chain.dart` use `LadderResult(rung: …, dispute: …)`.
- `chain/domain/package_paths.dart`: `inAnyPackage` moved unchanged with its doc comment.
- `run_chain.dart`: delete both and import the new files.
- `orchestrator_units_test.dart` imports `package:agentctl/src/chain/domain/package_paths.dart` for `inAnyPackage` (its cases stay where they are).

## Don't

- Don't change `inAnyPackage`'s signature or its `pubspec.lock` / `packages/` / `apps/` / `tool/agentctl/` rules.
