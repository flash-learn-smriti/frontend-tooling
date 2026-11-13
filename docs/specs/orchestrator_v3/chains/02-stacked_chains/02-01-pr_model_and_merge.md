---
id: 02-01
title: PR model, retarget, shared FakeGitHub, Repo.merge
goal: G3
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D8, D9, D32]
read: [tool/agentctl/lib/src/orchestrator/github.dart, tool/agentctl/lib/src/orchestrator/repo.dart, tool/agentctl/lib/src/shell.dart, tool/agentctl/test/run_chain_test.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/github.dart
  class PullRequest {
    PullRequest(this.number, this.url, this.state, {this.isDraft = false, this.base = '', this.headOid = ''});
    final String base;      // baseRefName
    final String headOid;   // headRefOid
    bool get ready;         // state == 'OPEN' && !isDraft
  }
  // GitHub (interface + GhCli):
  Future<PullRequest?> findPr({required String head, String? base});   // base null → any base
  Future<void> editPr(int number, {String? body, List<String> addLabels = const [], List<String> removeLabels = const [], String? base});
  // tool/agentctl/lib/src/orchestrator/repo.dart
  enum MergeOutcome { upToDate, merged, conflict }
  Future<MergeOutcome> merge(String ref, {required String message});   // on Repo; aborts on conflict
tests:
  - file: tool/agentctl/test/github_cli_test.dart
    cases:
      - "findPr asks gh for baseRefName and headRefOid and maps them"
      - "findPr without a base lists the head's PRs across every base"
      - "editPr with a base passes --base"
      - "a PR is ready when open and not a draft"
  - file: tool/agentctl/test/workflow_git_test.dart
    cases:
      - "Repo.merge merges a diverged branch with the given message"
      - "Repo.merge reports a conflict and leaves no merge in progress"
      - "Repo.merge of an ancestor reports up to date"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): PR base and head in the GitHub model; Repo.merge"
---
# 02-01 · PR model and `Repo.merge`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G3 · chain 02 is a [[specs/orchestrator_v3/notes/human_chain|human chain]]; rules in [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

Restack has the facts it needs (a PR's base and head commit, whether it's ready) and a safe merge primitive.

## Do

- Bump `tool/agentctl/pubspec.yaml` `version:` → 0.6.0 (first step of chain 02).
- [[specs/orchestrator_v3/notes/git_hub|GitHub]] `PullRequest`: add `base`, `headOid`, `ready`; `GhCli._pr` and every `--json` list gain `baseRefName,headRefOid`.
- `findPr`: `base` optional — omitted means no `--base` flag (the head's PR on any base); keep "prefer non-CLOSED".
- `editPr`: `base` → `--base <branch>`.
- Move `FakeGitHub` out of `run_chain_test.dart` into `tool/agentctl/test/_fake_github.dart` (imported by every test that needs it); its PRs record `base`, `headOid`, `isDraft`; `findPr` honours `base` when given; `editPr(base:)` updates the PR and logs `'retarget <number> <base>'`. See [[specs/orchestrator_v3/notes/fake_git_hub|FakeGitHub]].
- `tool/agentctl/test/_recording_shell.dart`: `RecordingShell implements Shell` — records `(exe, args)`, returns canned `ProcResult`s by a matcher; used by `github_cli_test.dart` (new file).
- `Repo.merge`: `git merge --no-ff --no-edit -m <message> <ref>`; "Already up to date" → `upToDate`; exit ≠ 0 with conflicts → `git merge --abort`, `conflict`.

## Don't

- Don't add a rebase or force-push helper.
- Don't keep a second copy of `FakeGitHub`.
