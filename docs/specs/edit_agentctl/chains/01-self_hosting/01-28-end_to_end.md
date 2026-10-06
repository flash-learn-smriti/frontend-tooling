---
id: 01-28
title: "a self-hosted step end to end"
packages: [tool/agentctl]
tdd: characterize
runner: human
decisions: [D3, D8, D32]
read: ["tool/agentctl/test/run_chain_test.dart", "tool/agentctl/test/_fixture.dart"]
files: []
tests:
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "a self-hosted agent step on tool/agentctl goes red, green, polish and check and commits its tool/agentctl files (A1, A13)"
      - "a self-hosted run halts when an agent edits justfile (A8)"
      - "a self-hosted step whose agent changed an unlisted hook fails check (A14)"
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/run_chain_test.dart"]
forbid: []
commit: "test(agentctl): a self-hosted step end to end"
---
# 01-28 · a self-hosted step end to end

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

One fixture proves the pieces meet: a [[specs/edit_agentctl/notes/self_hosting|self hosting]] step on `tool/agentctl`, run from a fake [[specs/edit_agentctl/notes/trusted_root|trusted root]], reaches its commit.

## Do

- `chainFixture` gains a `selfHosting` option: commits the flag and sets up a clean trusted root at the merge-base with `AGENT_TRUSTED_ROOT`.
- Fake agents edit `tool/agentctl/lib/…` and its test; gates run through the fake shell.
- A seam this exposes is fixed in a separate `fix(agentctl)` commit carrying the owning step's `Agent-Step` (D32).

## Don't

- Don't change `lib/` in this step's own commit.
