---
id: 01-16
title: "prompts and templates from the trusted root"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D3, D31]
read: ["tool/agentctl/lib/src/orchestrator/templates.dart", "tool/agentctl/lib/src/orchestrator/repo.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/templates.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
tests:
  - file: tool/agentctl/test/trusted_root_test.dart
    cases:
      - "a self-hosted run builds the system prompt from the trusted prompts (A6)"
      - "a self-hosted phase commit message comes from the trusted commit.md even when the worktree one changed (A32)"
      - "a self-hosted run renders PR and halt templates from the trusted root (A6)"
      - "(guard) without the flag prompts and templates come from the worktree (A28)"
passes_at_red: ["(guard) without the flag prompts and templates come from the worktree (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/trusted_root_test.dart"]
forbid: []
commit: "feat(agentctl): prompts and templates from the trusted root"
---
# 01-16 · prompts and templates from the trusted root

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

Under [[specs/edit_agentctl/notes/self_hosting|self hosting]] no agent-written prompt or template, `commit.md` included, reaches the run.

## Do

- `templates.dart`: the reader takes an optional `String Function(String rel)? read`; `Repo.templates` (`repo.dart:118`, `commit.md` at :301), `pr_body.dart`, `tracking.dart` get it from the run.
- `run_chain.dart`: [[specs/edit_agentctl/notes/chain_run|ChainRun]] takes the `TrustedRoot` and reads `basePromptFile` / `role.promptFile` through it.
- Grep `tool/agentctl/prompts` and `tool/agentctl/templates` under `lib/`: every run-path read goes through the root.

## Don't

- Don't change prompt or template names.
