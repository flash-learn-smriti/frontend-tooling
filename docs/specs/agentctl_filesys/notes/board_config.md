---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# BoardConfig

The Smriti GitHub Projects board: owner, number, field names and the Status option names.

Where it lives: after 05-01 `tool/agentctl/lib/src/github/domain/entities/board_config.dart`
(freezed), with `enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }`,
`const boardStatusKeys` (yaml key → status) and `const boardFieldKeys`; `config.dart` exports
them so every importer keeps compiling.

## Facts

- `const factory BoardConfig({required String owner, required int number, required Map<String, String> fields, required Map<BoardStatus, String> statuses})`.
- Parsed by `parseAgentctlConfig` (05-05); used by `BoardRepository`, `lifecycle`, `stack`,
  `feature`, `milestones`, `FakeBoard`.

## Decisions

D16, D17.
