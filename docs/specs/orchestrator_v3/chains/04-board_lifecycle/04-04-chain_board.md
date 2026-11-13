---
id: 04-04
title: chain run sets milestone, In progress and In review
goal: G8
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D16, D20]
read: [tool/agentctl/lib/src/orchestrator/run_chain.dart, tool/agentctl/lib/src/orchestrator/entry.dart, tool/agentctl/test/run_chain_test.dart]
stubs: |
  // ChainRun constructor gains: Board? board
  // tool/agentctl/lib/src/orchestrator/stack.dart
  /// True when every chain of [plan] other than [except] has a PR that is ready or merged.
  Future<bool> everyChainReady(GitHub gh, Plan plan, {required int except});
tests:
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "preflight sets the feature's milestone on the chain PR (A28)"
      - "preflight moves the card to In progress (A28)"
      - "wrap-up leaves the card In progress while another chain is not ready (A29)"
      - "the last chain's wrap-up moves the card to In review (A29)"
      - "a run without a board makes no board calls"
      - "a board missing Draft stops preflight before any GitHub write (A23)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): chain runs move the feature across the board"
---
# 04-04 · Chain run on the board

Part of [[specs/orchestrator_v3/plan|plan]] · goal G8 · transitions in [[specs/orchestrator_v3/notes/board|Board]].

## Goal

The board shows In progress while the orchestrator works and In review the moment the last chain waits for you.

## Do

- [[specs/orchestrator_v3/notes/chain_run|ChainRun]]: new optional `board` field; `runChainCommand` (`entry.dart`) builds [[specs/orchestrator_v3/notes/board|GhBoard]] from `AgentctlConfig.load(ws)` when present.
- `preflight()`: `board?.ensureReady()` right after plan-check, before restack or any GitHub write (A23). After the chain PR exists: when `github.issue(featureIssue).milestoneNumber` is set → `setMilestone(pr, number)` (always PATCH — idempotent; `PullRequest` has no milestone field); `board?.setStatus(featureIssue, inProgress)`.
- `wrapUp()` computes `final last = await everyChainReady(github, plan, except: chainNumber)` **once, at its start** (04-05 uses it before the wrap-up commit); `_finishOnGitHub()`, after `markReady`: `if (last) board?.setStatus(featureIssue, inReview)`.
- `everyChainReady` in `stack.dart`: `findPr(head: chainBranch(topic, tag))` for each other chain; missing → false.
- Tests: `chainFixture` + [[specs/orchestrator_v3/notes/board|FakeBoard]] + `FakeGitHub` with a milestone on the feature issue; a two-chain plan where chain 02's PR is absent vs. ready.

## Don't

- Don't move the card on a halt (D16).
- Don't make a board call before `ensureReady()` succeeded.
