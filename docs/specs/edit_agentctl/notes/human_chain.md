---
tags:
  - spec-note
topic: edit_agentctl
kind: term
---
# Human chain

A chain whose steps all carry `runner: human`. Chain 01 of this feature is one: it changes
`tool/`, `docs/`, `.claude/` and `justfile`, which agents cannot write until this feature lands
(and `tool/agentctl` only under [[specs/edit_agentctl/notes/self_hosting|self hosting]] after it).

How to run it:

1. `git switch -c feat-edit_agentctl--01 origin/feat-edit_agentctl` in this worktree.
2. Per step, in order, in an interactive Claude Code session: write the listed test cases, watch
   them fail, implement, run the step's `verify:`. Commit with the step's `commit:` subject and
   trailers `Agent-Topic: edit_agentctl`, `Agent-Chain: 01`, `Agent-Step: 01-SS`,
   `Agent-Phase: human`.
3. After the last step: `just agentctl-test`, `just docs-check`, `just plan-check TOPIC=edit_agentctl`
   all green.
4. Push, open a PR into `feat-edit_agentctl` (not draft), merge it with a merge commit; the
   feature PR into `dev` follows.
