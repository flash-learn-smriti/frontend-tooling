---
id: 01-06
title: "Step freezed in the plan domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D6, D20]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/step.dart
  - tool/agentctl/lib/src/spec.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/spec_docs_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Step freezed in the plan domain"
---
# 01-06 · Step freezed in the plan domain

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/step|Step]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

[[specs/break_chain_runner/notes/step|Step]] and `TestSpec` are freezed entities in `lib/src/plan/domain/entities/`; every importer of `spec.dart` compiles unchanged (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `plan/domain/entities/step.dart`: `TestSpec` and `Step` moved from `spec.dart` as `@freezed` classes per the note — `Step.parse` and every getter and private helper (`_string`, `_strings`, `_plain`, …) word for word, `Step._(…)` calls become the named factory. Commit the generated freezed part.
- `spec.dart`: delete both; add `export 'plan/domain/entities/step.dart';`. `Chain`, `Plan`, `tddModes`, `runnerModes` and the loader stay.
- If a test builds `Step` or `TestSpec` positionally, switch it to named arguments.

## Don't

- Don't type the frontmatter fields: `fields` stays a `Map<String, Object?>` read by the getters.
- Don't move `Chain` or `Plan`, and don't rewrite `spec.dart`'s importers.
