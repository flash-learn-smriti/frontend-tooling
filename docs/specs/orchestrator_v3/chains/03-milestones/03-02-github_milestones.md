---
id: 03-02
title: GitHub milestones, issue details and blocked-by links
goal: G5
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D17, D18, D19, D20]
read: [tool/agentctl/lib/src/orchestrator/github.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/github.dart
  class Issue {
    Issue(this.number, this.url, this.state, {this.title = '', this.body = '', this.milestone, this.milestoneNumber});
    final String title;
    final String body;
    final String? milestone;   // title
    final int? milestoneNumber;
  }
  class Milestone {
    const Milestone(this.number, this.title, {this.description = '', this.dueOn});
    final int number;
    final String title;
    final String description;
    final DateTime? dueOn;
  }
  // GitHub (interface + GhCli):
  Future<Issue> issue(int number);                                   // now with title, body, milestone
  Future<Milestone?> findMilestone(String title);
  Future<Milestone> createMilestone(String title, {String description = '', DateTime? dueOn});
  Future<void> updateMilestone(int number, {String? description, DateTime? dueOn});
  Future<List<Issue>> milestoneIssues(String title);
  Future<void> setMilestone(int issueOrPr, int milestone);
  Future<List<Issue>> blockedBy(int issue);
  Future<void> addBlockedBy(int issue, int blocker);
tests:
  - file: tool/agentctl/test/github_cli_test.dart
    cases:
      - "issue reads title, body and milestone"
      - "findMilestone matches the exact title across open and closed milestones"
      - "createMilestone posts title, description and due_on"
      - "setMilestone patches the issue or PR with the milestone number"
      - "addBlockedBy posts the blocker's numeric id to dependencies/blocked_by (A21)"
      - "addBlockedBy ignores a link that already exists (A41)"
      - "blockedBy maps REST's lower-case open state so the blocker counts as open (A24)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): milestones and issue dependencies in the GitHub client"
---
# 03-02 · Milestones and dependencies API

Part of [[specs/orchestrator_v3/plan|plan]] · goal G5 · client described in [[specs/orchestrator_v3/notes/git_hub|GitHub]].

## Goal

agentctl can read and write milestones, an issue's milestone and body, and GitHub's native "blocked by" links.

## Do

- `issue()`: `gh issue view N --json number,url,state,title,body,milestone`.
- Milestones through REST: `gh api 'repos/{owner}/{repo}/milestones?state=all&per_page=100'` (find, exact title), `-X POST … -f title= -f description= [-f due_on=<ISO>]` (create), `-X PATCH …/milestones/N` (update).
- `milestoneIssues`: `gh issue list --milestone <title> --state all --json number,url,state,title,body,milestone --limit 200`.
- `setMilestone`: `gh api -X PATCH repos/{owner}/{repo}/issues/N -F milestone=<number>` (works for PRs too).
- `blockedBy`: `gh api repos/{owner}/{repo}/issues/N/dependencies/blocked_by`; `addBlockedBy`: read the blocker's `.id` (as `addSubIssue` does), `-X POST …/issues/N/dependencies/blocked_by -F issue_id=<id>`, swallow an "already" error (A41 idempotence).
- REST returns `state` as `open` / `closed`: upper-case it into `Issue` (its `open` getter checks `OPEN`).
- `addBlockedBy`: check `blockedBy(issue)` first and return when the blocker is already there; don't rely on an error message.
- `due_on`: GitHub wants `YYYY-MM-DDT00:00:00Z`; send the date at midnight UTC; compare due dates by date only (GitHub may read back a shifted time).
- Add every method to [[specs/orchestrator_v3/notes/fake_git_hub|FakeGitHub]] with `issues`, `milestones`, `blockedByLinks` state and one `events` entry each.
- Tests use `RecordingShell` (02-01) and assert the exact argv.

## Don't

- Don't use `gh issue edit --milestone` — it takes a title and fails on duplicates; use the number.
