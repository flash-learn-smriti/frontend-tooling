---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: entity
---
# Amendment

The plan-amender's answer, parsed: a `summary` of what changed and why, and `edits`, the whole new content of each step file it changes, by repository path.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/amendment.dart`, `Amendment` (freezed) and `Amendment.fromResult`.

## Facts

- `fromResult` takes the role's `structured` map and returns `Either<String, Amendment>`; its Left is the refusal reason, worded as in [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].
- `edits` keeps the order the agent gave and is never empty on a Right.

## Decisions

D3, D10.
