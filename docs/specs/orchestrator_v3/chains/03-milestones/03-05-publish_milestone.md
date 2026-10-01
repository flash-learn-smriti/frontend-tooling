---
id: 03-05
title: publish-milestone
goal: G6
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D14, D17, D18, D19, D21]
read: [tool/agentctl/lib/src/orchestrator/feature.dart, tool/agentctl/lib/agentctl.dart, tool/agentctl/test/_fixture.dart, justfile]
stubs: |
  // tool/agentctl/lib/src/orchestrator/milestones.dart
  Future<GateResult> publishMilestone(Workspace ws, String slug, {required GitHub gh, required Board? board, required AgentctlConfig config, void Function(String line)? say});
  String featureIssueBody(ScheduledFeature scheduled);   // brief + '<!-- agentctl:estimate steps=<max> days=<days> -->'
tests:
  - file: tool/agentctl/test/publish_milestone_test.dart
    cases:
      - "creates the milestone and two issues, reuses #163, and puts all three in the milestone and on the board (A18)"
      - "new board items are Backlog and #163 keeps its status (A18)"
      - "a second run with no changes makes no create calls (A19)"
      - "reports a milestone issue missing from the note and closes nothing (A20)"
      - "marks B's issue blocked by A's (A21)"
      - "fails on a cycle before any commit or GitHub call (A22)"
      - "fails on a board missing Draft before the first GitHub write (A23)"
      - "sets Priority, Size, Estimate, Start and Target date, and the milestone due date (A42, A43)"
      - "refuses off dev or with other uncommitted changes before any commit or GitHub call (A50)"
      - "commits the note to dev and pushes it"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): publish-milestone"
---
# 03-05 · `publish-milestone`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G6 · format in [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]], board in [[specs/orchestrator_v3/notes/board|Board]].

## Goal

One command turns a milestone note into a committed note on `dev`, a GitHub milestone, feature issues with dependencies, and scheduled board cards — safely re-runnable.

## Do

- Order: (1) current branch is `dev` and the only uncommitted path is `docs/milestones/<slug>.md` → else [[specs/orchestrator_v3/notes/gate_error|GateError]] (A50); (2) `MilestoneNote.parse` + `schedule`; (3) `board?.ensureReady()`; (4) when the note changed, commit `docs(milestone): <slug>` scoped to the note and push `dev` (an unchanged note skips the commit) (reject → [[specs/orchestrator_v3/notes/gate_error|GateError]] "pull first"); (5) GitHub writes.
- Milestone: `findMilestone(title)` ?? `createMilestone(title, description: <first paragraph of ## Goal> + note path, dueOn: latest target)`; existing → `updateMilestone` only when description or due date differ.
- Per feature: `issue:` given → `gh.issue(n)`; else the milestone issue whose title equals the feature title; else `createIssue(title, body: featureIssueBody(...))`. Then `setMilestone` when it isn't already set.
- Board per feature: if `board.status(n)` is null → `setStatus(n, backlog)`; always `setFields(priority, size, estimate: days, start, target)`.
- Dependencies: for each `depends_on` topic → its issue; `'#<n>'` → `n`; `addBlockedBy(feature, blocker)` unless `blockedBy(feature)` already has it.
- Report (say + `GateResult.data`): created / reused / updated per issue, and `'#n is in the milestone but not in the note'` for extras (A20) — never close.
- `lib/agentctl.dart` `case 'publish-milestone'` (from the main checkout; loads `AgentctlConfig`, builds [[specs/orchestrator_v3/notes/board|GhBoard]] when configured); `usage` line; `justfile` `publish-milestone *ARGS` (SLUG=).
- Tests: a `Fixture` repo on `dev` with a bare origin, `FakeGitHub`, [[specs/orchestrator_v3/notes/board|FakeBoard]]; "no create calls" = no `createMilestone` / `createIssue` / `setStatus` events on the second run.

## Don't

- Don't close, delete or re-title issues; don't touch Status of items already on the board.
- Don't make any GitHub **write** before the commit and push succeeded (`ensureReady` only reads).
