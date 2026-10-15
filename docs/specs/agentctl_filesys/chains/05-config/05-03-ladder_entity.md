---
id: 05-03
title: "LadderConfig entity and parser"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D28]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/ladder_config.dart
  - tool/agentctl/lib/src/config.dart
stubs: |
  // tool/agentctl/lib/src/chain/domain/entities/ladder_config.dart — freezed; config.dart exports it
  @freezed abstract class RoleRungs with _$RoleRungs { const factory RoleRungs({int? start, int? max}) = _RoleRungs; }
  @freezed abstract class LadderConfig with _$LadderConfig {
    const LadderConfig._();
    const factory LadderConfig({@Default(defs.ladder) List<defs.Rung> rungs, @Default(<String, RoleRungs>{}) Map<String, RoleRungs> roles}) = _LadderConfig;
    int startRung(String role) => throw UnimplementedError('tdd-stub');
    int maxRung(String role) => throw UnimplementedError('tdd-stub');
    static LadderConfig load(Workspace ws, {ConfigReader? read}) => throw UnimplementedError('tdd-stub'); // shim
  }
  Either<Failure, List<defs.Rung>> parseLadder(Object? node) => throw UnimplementedError('tdd-stub');
  Either<Failure, Map<String, RoleRungs>> parseRoles(Object? node, int rungCount) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/domain/entities/ladder_config_test.dart
    cases:
      - "parseLadder of null is today's five rungs and of config.yaml's list is the same rungs numbered from 1 (A11)"
      - "an empty or non-list ladder, a bad model or effort, and an entry without both fail word for word (A11)"
      - "parseRoles of null is empty; a non-map, a non-ladder role and a role without rungs fail word for word (A11)"
      - "a rung outside 1..rungCount and a start beyond its max fail word for word (A11)"
      - "startRung and maxRung fall back to 1 and the rung count (A11)"
      - "LadderConfig.load reads the worktree file through the shim (A11)"
passes_at_red: []
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/ladder_config_test.dart test/config_test.dart"
forbid: ['\bprint\(', 'throw GateError']
commit: "feat(agentctl): LadderConfig entity and parser"
---
# 05-03 · LadderConfig entity and parser

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ladder_config|LadderConfig]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/config_reader|ConfigReader]].

## Goal

The ladder and role bounds are freezed entities with pure parsers carrying today's texts (A11).

## Do

- `ladder_config.dart` per `stubs:`; `parseLadder` is today's `_rungs` + `_rungMap` returning `Left(Failure.parse('tool/agentctl/config.yaml', …))` for `'ladder must be a non-empty list'`, `'ladder[$i].$key must be one of ${allowed.join(', ')}'`, `'ladder[$i] needs a model and an effort'`; `parseRoles` is today's `_roles` with `'roles is not a map'`, `'roles.$name is not a ladder role (…)'`, `'roles.$name needs start_rung and/or max_rung'`, `'roles.$name.$field must be a rung from 1 to $rungCount'`, `'roles.$name start_rung … is beyond its max_rung …'`. Generated part committed.
- The `load` shim: `configText`, `loadYaml`, `parseLadder(root?['ladder'])` then `parseRoles(root?['roles'], rungs.length)`, each `.orThrow()`.
- `config.dart`: delete `RoleRungs` and `LadderConfig`; export the entity file. `defs` is `orchestrator/roles.dart` as today.

## Don't

- Don't add the `export` to `config.dart` while it still declares the class (an export conflict): the test-writer imports the entity file directly at red, and the implementer deletes the old class and adds the export in the same green edit.

- Don't reorder the checks: `config_test.dart` pins which error wins when two apply.
