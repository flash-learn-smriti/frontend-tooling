---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# Step

One parsed `CC-SS-slug.md` step file. Today in `tool/agentctl/lib/src/spec.dart`; moves to
`tool/agentctl/lib/src/plan/domain/entities/step.dart` as a freezed class.

## Facts

- Fields `path`, `fields` (`Map<String, Object?>`), `body`, `issues` (`List<String>`).
  `factory Step.parse(path, content)` and every getter (`id`, `title`, `tdd`, …, `tests`)
  keep their code; `TestSpec` moves with it, freezed too (`file`, `cases`).
- `spec.dart` keeps `Chain`, `Plan`, `tddModes`, `runnerModes` and the plan loader, and adds
  `export 'plan/domain/entities/step.dart';` so its 8 importers don't change.
- Today's private constructor `Step._(path, fields, body, issues)` becomes the freezed
  factory with named parameters; only `Step.parse` calls it.

## Decisions

D6
