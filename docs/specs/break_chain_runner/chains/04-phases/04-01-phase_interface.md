---
id: 04-01
title: "The Phase interface and step scope helpers"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D8, D29]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/step_scope.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/', '@(LazySingleton|Injectable|Singleton)\b']
commit: "refactor(agentctl): the Phase interface"
---
# 04-01 · The Phase interface and step scope helpers

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/phase|Phase]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

The [[specs/break_chain_runner/notes/phase|Phase]] interface exists and the step helpers every phase uses are functions of their own (A1, A5).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.62.0` → `0.63.0` (first step of chain 04; no later step of the chain changes it).
- `chain/domain/phase.dart`: `abstract interface class Phase` exactly as the note's signature, with a doc comment per member; nothing implements it yet.
- `chain/presentation/phases/step_scope.dart`: `List<String> dirsOf(Workspace ws, Step s)`, `bool Function(String) inStep(Workspace ws, Step s)`, `String scopeOf(Step s)`, `String lowerFirst(String s)` (`_lower`) and `String commitType(Step s)` (`_type`) moved unchanged apart from taking `ws`; `hasRed` stays in `run_access.dart` (01-08).
- `run_chain.dart`: delete them and call the functions (`dirsOf(ws, s)` …).

## Don't

- Don't register anything in the container in this step.
- Don't change a commit subject: `lowerFirst` and `commitType` are today's `_lower` and `_type`.
