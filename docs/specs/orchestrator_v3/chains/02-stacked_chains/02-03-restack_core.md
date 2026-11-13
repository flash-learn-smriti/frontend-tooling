---
id: 02-03
title: restack merged, squashed, closed and out-of-order lower chains
goal: G3
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D9, D10]
read: [tool/agentctl/lib/src/orchestrator/repo.dart, tool/agentctl/lib/src/spec.dart, tool/agentctl/test/run_chain_test.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/stack.dart
  /// Brings every chain branch of [topic] up to date with what's below it. Returns one line per action taken.
  /// Throws GateError (nothing pushed) on a squash-merged, closed-unmerged or out-of-order lower chain, or a conflict.
  Future<List<String>> restack(Workspace ws, String topic, Plan plan, GitHub gh);
tests:
  - file: tool/agentctl/test/restack_test.dart
    cases:
      - "after chain 01 merges with a merge commit, chain 02 retargets to the feature branch and merges it in with fast-forward pushes (A11)"
      - "a squash-merged chain 01 stops restack with merge-commit advice and pushes nothing (A12)"
      - "a chain 01 PR closed without merging stops restack (A13)"
      - "chain 02 merged while chain 01 is unmerged stops restack (A17)"
      - "restack with nothing merged or changed takes no action"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): restack stacked chains after merges"
---
# 02-03 · Restack core

Part of [[specs/orchestrator_v3/plan|plan]] · goal G3 · rules in [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

After you merge a lower chain (with a merge commit), the chain above it targets the feature branch and contains the merge — without rewriting history. Wrong merges stop it loudly.

## Do

- `restack`: `repo.fetch()`; walk the plan's chains in order, pairing each chain that has a PR (`findPr(head:)`) with the one above it.
- Lower closed and not merged → [[specs/orchestrator_v3/notes/gate_error|GateError]] (A13).
- Lower merged: if its `headOid` is not an ancestor of `origin/feat-<t>` → `GateError('chain NN was squash-merged — merge chain PRs with a merge commit; see <url>')` (A12). Else, if the upper PR's base is still `feat-<t>--NN`: `editPr(upper, base: 'feat-<t>')`, check out the upper branch, `Repo.merge('origin/feat-<t>')`, `Repo.push(upper)` (no force) (A11).
- Upper merged while lower isn't → `GateError('chain NN+1 was merged before chain NN')` (A17).
- Skip an upper chain that has no PR or no remote branch yet. Check out a missing local branch with `git switch --track origin/<branch>`; fast-forward an existing local branch to `origin/<branch>` before merging, or the push is rejected.
- Close the sub-issue of every merged chain that is still open (comment "Accepted: … was merged.").
- Return lines like `'chain 02: retargeted to feat-t, merged origin/feat-t'`; restore the branch that was checked out; refuse to start with a dirty tree.
- Tests in a new `restack_test.dart` on the `chainFixture()` repo with a bare origin: build `feat-topic--01` and `--02`, simulate merges with real `git merge --no-ff` (merge commit) or `git merge --squash` + commit (squash) on `feat-topic`, push, and set `FakeGitHub` PR states and `headOid`s to match. Assert pushes are fast-forward by checking the old remote sha is an ancestor of the new one.

## Don't

- Don't rebase and don't force-push, ever.
- Don't handle hand fixes on a lower branch yet — 02-04.
