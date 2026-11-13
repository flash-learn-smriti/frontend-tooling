---
id: 03-03
title: Smriti board client
goal: G5
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D14, D16]
read: [tool/agentctl/lib/src/orchestrator/github.dart, tool/agentctl/lib/src/shell.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/board.dart
  abstract interface class Board {
    Future<void> ensureReady();                         // GateError naming every missing option
    Future<BoardStatus?> status(int issue);             // null when not on the board
    Future<void> setStatus(int issue, BoardStatus status);
    Future<void> setFields(int issue, {String? priority, String? size, int? estimate, DateTime? start, DateTime? target});
    Future<DateTime?> startDate(int issue);             // the item's Start date, null when unset or not on the board
  }
  class GhBoard implements Board { GhBoard(Shell shell, String cwd, BoardConfig config); }
tests:
  - file: tool/agentctl/test/board_test.dart
    cases:
      - "ensureReady fails naming every missing Status option before any write (A23)"
      - "ensureReady passes when all six statuses exist"
      - "setStatus adds an issue that is not on the board, then sets its status (A30)"
      - "setStatus on an item already on the board only updates the field"
      - "setFields writes priority, size, estimate and both dates"
      - "startDate reads the item's Start date and is null when unset"
      - "a missing project scope is reported with the gh auth refresh hint"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): Smriti project board client"
---
# 03-03 · Board client

Part of [[specs/orchestrator_v3/plan|plan]] · goal G5 · behaviour in [[specs/orchestrator_v3/notes/board|Board]].

## Goal

agentctl can move a feature issue across the Smriti board and fill its planning fields, and refuses to start when the board lacks an option it needs.

## Do

- [[specs/orchestrator_v3/notes/board|GhBoard]] talks GraphQL via `gh api graphql --input @INPUT` (same `@INPUT` temp-file trick as `GhCli._gh`; share a helper rather than copy it).
- Lookups (once per instance, cached): the user project `{user(login: owner) {projectV2(number: N) {id fields(first: 50) {… on ProjectV2SingleSelectField {id name options {id name}} … on ProjectV2Field {id name dataType}}}}}`.
- `ensureReady`: every status option name from the config, plus `P0`–`P2` and `XS`–`XL`, must exist → else `GateError('Smriti board is missing Status option(s): Draft')` (list every missing name per field).
- Item lookup: the issue's node id via REST (`gh api repos/{owner}/{repo}/issues/N --jq .node_id` — GraphQL bodies get no `{owner}/{repo}` substitution), then its `projectItems` for this project id; absent → `addProjectV2ItemById(projectId, contentId: <node id>)`.
- `setStatus` / `setFields`: `updateProjectV2ItemFieldValue` with `singleSelectOptionId`, `number`, or `date` (`YYYY-MM-DD`); `null` arguments are skipped.
- A `gh` error mentioning `project` scope → [[specs/orchestrator_v3/notes/gate_error|GateError]] with `gh auth refresh -h github.com -s read:project,project`.
- `tool/agentctl/test/_fake_board.dart`: `FakeBoard implements Board` with `statuses` (issue → status), `fields`, `options` (to simulate a missing `Draft`) and `events`.
- `board_test.dart` drives [[specs/orchestrator_v3/notes/board|GhBoard]] with `RecordingShell` returning canned GraphQL JSON and asserts the mutation order (no mutation before `ensureReady` succeeded).

## Don't

- Don't create or modify field options from code (D14) — only read them.
