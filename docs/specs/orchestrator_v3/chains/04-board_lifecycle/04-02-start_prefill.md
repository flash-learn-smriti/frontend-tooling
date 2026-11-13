---
id: 04-02
title: feature-start milestone, brief, estimate and Draft
goal: G7
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D16, D20, D22, D23]
read: [tool/agentctl/lib/src/orchestrator/feature.dart, tool/agentctl/lib/src/commands/spec_docs.dart, docs/_templates/spec_requirements.md]
stubs: |
  // tool/agentctl/lib/src/orchestrator/lifecycle.dart
  class StartInfo {
    const StartInfo({this.milestone, this.milestoneUrl, this.brief = '', this.estimateSteps, this.estimateDays, this.forcedPast = const []});
    final String? milestone, milestoneUrl;
    final String brief;
    final int? estimateSteps, estimateDays;
    final List<int> forcedPast;
  }
  Future<StartInfo> readStartInfo(GitHub gh, int issue, {List<int> forcedPast = const []});
  String applyStartInfo(String requirements, StartInfo info);
  Future<void> startOnBoard(Board? board, int issue);          // → Draft
  // tool/agentctl/lib/src/commands/spec_docs.dart
  String setFrontmatterValue(String doc, String key, String value);   // replaces or appends inside the leading frontmatter
tests:
  - file: tool/agentctl/test/lifecycle_test.dart
    cases:
      - "Overview holds the issue brief without the estimate marker (A25)"
      - "the Milestone row links the issue's milestone (A25)"
      - "the Milestone row reads a dash when the issue has no milestone (A26)"
      - "estimate_steps and estimate_days come from the issue's estimate marker"
      - "a forced start writes a Forced start row naming each blocker (A24)"
      - "startOnBoard moves the card to Draft (A25)"
  - file: tool/agentctl/test/spec_docs_test.dart
    cases:
      - "setFrontmatterValue replaces an existing key and appends a missing one"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): feature-start carries the issue's milestone and brief"
---
# 04-02 · Start from the issue

Part of [[specs/orchestrator_v3/plan|plan]] · goal G7 · rules in [[specs/orchestrator_v3/notes/estimates|estimates]] and [[specs/orchestrator_v3/notes/board|Board]].

## Goal

A feature started from a milestone issue opens with its brief, milestone and estimate already in requirements.md, and its card shows Draft.

## Do

- `docs/_templates/spec_requirements.md`: add `| **Milestone** | {{milestone}} |` after the GitHub issue row; `newSpec` renders `{{milestone}}` as `—` by default.
- `readStartInfo`: `gh.issue(n)` → milestone title and URL (`<repo url>/milestone/<number>` via `findMilestone`), body minus the `<!-- agentctl:estimate … -->` line (trimmed) as `brief`, `steps=` / `days=` from that line.
- `applyStartInfo`: replace the Overview section's body (keep its HTML comment) with `brief` when non-empty; set the Milestone cell to `[<title>](<url>)` or `—`; when `forcedPast` is non-empty add `| **Forced start** | forced past #m, #k |` after the Milestone row; `setFrontmatterValue` for `estimate_steps` / `estimate_days` when present.
- `setFrontmatterValue` in `spec_docs.dart`; make `setFrontmatterStatus` call it.
- `featureStart`: after the requirements file exists in the worktree and before its commit, `applyStartInfo`; after the push, `startOnBoard(board, issue)` (no-op when `board` is null).
- `startOnBoard`: `board.ensureReady()` then `setStatus(issue, draft)`. `featureStart` makes no other GitHub write, so this is its first.

## Don't

- Don't overwrite an Overview the user already filled in (a spec moved from the main checkout keeps its text; only an Overview that is still just the template comment gets the brief).
