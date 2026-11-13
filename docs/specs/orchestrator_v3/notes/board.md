---
tags:
  - spec-note
topic: orchestrator_v3
kind: component
---
# Board

The **Smriti** GitHub Projects (v2) board, user `Shakleen`, project number 8 — read from [[specs/orchestrator_v3/notes/agentctl_config|AgentctlConfig]].

- `abstract interface class Board` in `tool/agentctl/lib/src/orchestrator/board.dart`, implemented by `GhBoard` (GraphQL through [[specs/orchestrator_v3/notes/git_hub|GitHub]]'s `gh`) and `FakeBoard` in `tool/agentctl/test/_fake_board.dart`.
- Items are **feature issues**, never PRs. Every write adds the issue to the board first if it isn't there.
- `enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }`, mapped to option names by the config (`Backlog`, `Draft`, `Ready`, `In progress`, `In review`, `Done`). The live board has no `Draft` until you add it by hand once.
- `ensureReady()` reads the Status/Priority/Size options once and throws `GateError('Smriti board is missing Status option(s): Draft')` (every missing name) — every board-writing command calls it **before its first GitHub write** (A23).
- Fields written: Status, Priority (`P0`–`P2`), Size (`XS`–`XL`), Estimate (number, days), Start date, Target date.
- `gh` needs the `project` scope; a scope error is rethrown with the hint `gh auth refresh -h github.com -s read:project,project`.

| When | Status |
| --- | --- |
| `publish-milestone` adds a new item | Backlog |
| `feature-start` | Draft |
| `publish-plan` | Ready |
| a chain preflight | In progress |
| wrap-up when every chain is ready or merged | In review |
| `feature-finish` | Done |
