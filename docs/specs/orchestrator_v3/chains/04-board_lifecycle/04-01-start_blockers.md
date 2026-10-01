---
id: 04-01
title: feature-start refuses open blockers
goal: G7
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D19, D32]
read: [tool/agentctl/lib/src/orchestrator/feature.dart, tool/agentctl/lib/agentctl.dart, justfile]
stubs: |
  // tool/agentctl/lib/src/orchestrator/lifecycle.dart
  Future<List<Issue>> openBlockers(GitHub gh, int issue);
  /// null when the start may go ahead; otherwise the refusal. With [force] never refuses.
  Future<GateResult?> checkBlockers(GitHub gh, int issue, {required bool force});
  // tool/agentctl/lib/src/orchestrator/feature.dart — new named parameters
  Future<GateResult> featureStart(Workspace ws, String topic, String? issue, String sdk, Say say, {GitHub? gh, Board? board, bool force = false});
tests:
  - file: tool/agentctl/test/lifecycle_test.dart
    cases:
      - "feature-start refuses while the issue is blocked by an open issue and creates no worktree (A24)"
      - "the refusal lists every open blocker (A24)"
      - "closed blockers do not block"
      - "FORCE proceeds past open blockers and reports them (A24)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): feature-start waits for blocking features"
---
# 04-01 · Blocked features can't start

Part of [[specs/orchestrator_v3/plan|plan]] · goal G7 · chain 04 is a [[specs/orchestrator_v3/notes/human_chain|human chain]]; rules in [[specs/orchestrator_v3/notes/board|Board]].

## Goal

A feature can't start while a feature it depends on is unfinished, unless you force it.

## Do

- Bump `tool/agentctl/pubspec.yaml` `version:` → 0.8.0 (first step of chain 04).
- `lifecycle.dart` `openBlockers`: `gh.blockedBy(issue)` filtered to `open`.
- `featureStart`: when `issue` and `gh` are given, check blockers **first** — after topic validation and the `-wk-` check, before `repo.fetch()` or any worktree command; open blockers and `!force` → `GateResult(ok: false, summary: 'feature #n is blocked by open #m, #k — finish them first or pass FORCE=1')`.
- With `force`, keep the list for 04-02's metadata row (`forcedPast`) and say it.
- `lib/agentctl.dart` `feature-start`: pass `gh()`, the board when configured, and `--force`; `justfile` `feature-start` accepts `FORCE=1` → `--force`.
- `checkBlockers` holds the logic; the FORCE case tests it directly (going through `featureStart` would run fetch, worktree, pub get and codegen). The refusal cases call `featureStart` in a `Fixture.create()` workspace (not inside a `-wk-` dir) with `FakeGitHub` blockers and assert the result and that `git worktree list` is unchanged.

## Don't

- Don't read dependencies from the milestone note — GitHub's links are the source (D19).
