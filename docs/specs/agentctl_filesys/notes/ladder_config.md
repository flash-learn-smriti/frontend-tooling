---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# LadderConfig

The escalation ladder (`ladder:`) and per-role rung bounds (`roles:`).

Where it lives: after 05-03 `tool/agentctl/lib/src/chain/domain/entities/ladder_config.dart`
(freezed `LadderConfig` and `RoleRungs`), with `parseLadder(Object? node)` and
`parseRoles(Object? node, int rungCount)` beside them; exported from `config.dart`.

## Facts

- `LadderConfig({List<Rung> rungs = defs.ladder, Map<String, RoleRungs> roles = const {}})`,
  `startRung(role)` (`?? 1`), `maxRung(role)` (`?? rungs.length`); `RoleRungs({int? start, int? max})`.
- Models `haiku|sonnet|opus`, efforts `low|medium|high`; a ladder role is one whose
  `defs.roles[name]?.onLadder` is true (`orchestrator/roles.dart`).
- Error reasons: see [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]].

## Decisions

D16.
