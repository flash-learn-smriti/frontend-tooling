---
id: 05-01
title: "BoardConfig and BoardStatus entities"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D17, D20, D28]
read: []
files:
  - tool/agentctl/lib/src/github/domain/entities/board_config.dart
  - tool/agentctl/lib/src/config.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
stubs: |
  // not a tdd-stub: value declarations; the key-map cases fail on the empty stub values
  // tool/agentctl/lib/src/github/domain/entities/board_config.dart — freezed
  enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }
  /// yaml key → status: backlog, draft, ready, in_progress, in_review, done.
  const Map<String, BoardStatus> boardStatusKeys = {};   // stub value; the real map at green
  /// status, priority, size, estimate, start, target.
  const List<String> boardFieldKeys = [];                // stub value; the real list at green
  @freezed abstract class BoardConfig with _$BoardConfig {
    const factory BoardConfig({required String owner, required int number, required Map<String, String> fields, required Map<BoardStatus, String> statuses}) = _BoardConfig;
  }
tests:
  - file: tool/agentctl/test/github/domain/entities/board_config_test.dart
    cases:
      - "boardStatusKeys maps the six yaml keys to the six statuses in config.yaml order (A11)"
      - "boardFieldKeys lists status, priority, size, estimate, start, target (A11)"
      - "two BoardConfigs with the same values are equal (A11)"
      - "config.dart exports the same BoardStatus and BoardConfig types as the entity file (A11)"
passes_at_red: ["two BoardConfigs with the same values are equal (A11)"]
exemplar: tool/agentctl/test/github/domain/entities/github_entities_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/github/domain/entities/board_config_test.dart test/core/layout/line_cap_test.dart test/structure_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): BoardConfig and BoardStatus entities"
---
# 05-01 · BoardConfig and BoardStatus entities

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/board_config|BoardConfig]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]].

## Goal

The board config is a freezed entity in the github domain, `config.dart` is under the line cap and off the allowlist (A11, A12).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.58.0` → `0.59.0` (first step of this chain; no later step of the chain bumps it).
- `board_config.dart` per `stubs:` with the real `boardStatusKeys`/`boardFieldKeys` (today's `_statusKeys`/`_fieldKeys` in `config.dart`); generated freezed part committed; codegen run before the self-check.
- `config.dart`: delete `BoardStatus`, `_statusKeys`, `_fieldKeys` and `BoardConfig`; add `export 'github/domain/entities/board_config.dart';`; `AgentctlConfig.load` uses `boardStatusKeys`/`boardFieldKeys`. The file is now under 400 lines: remove `'lib/src/config.dart'` from `lineCapAllowlist` in `line_cap.dart` (a stale entry fails `structure_test`).
- The export case imports `package:agentctl/src/config.dart` as `cfg` and the entity file as `ent` and asserts `identical(cfg.BoardStatus, ent.BoardStatus)` and `identical(cfg.BoardConfig, ent.BoardConfig)`; it passes at red only once the old declarations are deleted and the export written, so the test-writer does that at red.

## Don't

- Don't rewrite any importer of `config.dart` (D17); `board_repository_interface.dart` keeps importing it until `agentctl_commands`.
- Don't touch `AgentctlConfig`, `Budgets`, `LadderConfig`, `ForbidRule` bodies beyond the key-map rename.
