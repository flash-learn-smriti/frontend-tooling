---
id: 03-09
title: Agent prompts say device runs happen in the gates
packages: [tool/agentctl]
tdd: none
decisions: [D5, D19]
read: []
files:
  - tool/agentctl/prompts/test-writer.md
  - tool/agentctl/prompts/implementer.md
  - tool/agentctl/prompts/fixer.md
verify:
  - "cd tool/agentctl && dart test test/prompts_test.dart"
forbid: ['tdd-stub']
commit: "docs(agentctl): prompts explain device runs"
---
# 03-09 · Prompts

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]].

## Goal

An agent that runs `t` on an `integration_test/` file and gets "device runs happen in the gates" knows what to do
([[specs/agentctl_integration_test/notes/d5_agent_t|D5]]), and the test-writer caps each device case itself ([[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]).

## Do

- Beside each prompt's `agentctl.dart t <files>` line, one sentence: an `integration_test/` file can't run from your
  sandbox and `t` says "device runs happen in the gates"; don't retry or work around it — finish, and the gate runs it.
- `test-writer.md`: also say that helpers under `integration_test/` and `test/harness/` are test code you write and that
  later steps may extend, and that every `testWidgets` in an `integration_test/` file passes
  `timeout: const Timeout(Duration(minutes: 5))` — a device run ignores `--timeout`
  ([[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]).

## Don't

- Don't write a stub marker into any prompt; the green gate's stub scan reads them.
- Don't change `lint-fixer.md` or `brief_fragments.dart`.
