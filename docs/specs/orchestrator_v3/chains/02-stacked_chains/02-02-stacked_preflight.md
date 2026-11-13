---
id: 02-02
title: stacked preflight
goal: G3
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D8]
read: [tool/agentctl/lib/src/orchestrator/run_chain.dart, tool/agentctl/lib/src/orchestrator/paths.dart, tool/agentctl/test/run_chain_test.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/stack.dart
  /// Where chain [tag] branches from and what its PR targets, given the previous chain's PR.
  /// Throws GateError naming the previous PR's URL when it is missing, a draft, or closed unmerged.
  ({String baseRef, String prBase}) stackBase(String topic, String tag, PullRequest? previous);
tests:
  - file: tool/agentctl/test/stack_test.dart
    cases:
      - "stackBase stacks on a ready previous chain (A9)"
      - "stackBase uses the feature branch once the previous chain is merged"
      - "stackBase refuses a draft previous chain with its URL (A10)"
      - "stackBase refuses a previous chain closed without merging (A13)"
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "chain 02 branches from chain 01's branch and its PR targets it while 01 is ready (A9)"
      - "chain 02 stops with chain 01's PR URL while 01 is a draft (A10)"
      - "chain 02 preflight starts while the worktree is on chain 01's branch (A15)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): stack a chain on the previous ready chain"
---
# 02-02 · Stacked preflight

Part of [[specs/orchestrator_v3/plan|plan]] · goal G3 · rules in [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

Chain NN+1 starts as soon as NN is ready, on top of NN, instead of waiting for NN's merge.

## Do

- New `tool/agentctl/lib/src/orchestrator/stack.dart` with `stackBase`: previous null → `GateError('chain <prev> has no PR yet — run it first')`; merged → `(baseRef: 'origin/feat-<t>', prBase: 'feat-<t>')`; ready → `(baseRef: 'origin/feat-<t>--<prev>', prBase: 'feat-<t>--<prev>')`; draft → `GateError('chain <prev> is not ready yet: <url>')`; closed → `GateError('chain <prev> was closed without merging: <url>')`.
- [[specs/orchestrator_v3/notes/chain_run|ChainRun]] `preflight()`: replace the "previous chain must be merged" block with `findPr(head: chainBranch(topic, prev))` (any base) + `stackBase`; chain 01 keeps `origin/feat-<t>` / `feat-<t>`.
- `baseRef` becomes a field set in preflight from `stackBase` (it's a getter today); branch creation (`switch -c branch baseRef`) and the PR's `base:` use it; `findPr` for the chain's own PR passes no base.
- The branch check accepts, besides `feat-<t>` and the chain's own branch, any `feat-<t>--NN` of the topic when the tree is clean — `feature-run` finishes chain N on its branch and starts N+1 from there.
- Drop `base:` from the other `findPr` calls on chain branches (`refreshFeaturePr` in `run_chain.dart`, `rollback` in `feature.dart`) — stacked PRs don't target `feat-<t>`.
- Close the previous chain's sub-issue only when the previous PR is **merged** (unchanged message).
- Tests: build chain 02 as in the [[specs/orchestrator_v3/notes/chain_run|ChainRun]] note; push `feat-topic--01` with a commit; set `gh.prs['feat-topic--01']` ready (open, not draft) or draft.

## Don't

- Don't touch the rebase block yet — 02-04 replaces it with restack.
- Don't stack on a chain whose PR is merely `agent:running`.
