---
id: 03-01
title: "runFixed can hand back a run that went over its token limit"
packages: [tool/agentctl]
tdd: strict
version: 0.86.0
decisions: [D29]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/agent_launcher.dart
stubs: |
  // lib/src/chain/presentation/agents/agent_launcher.dart — not a tdd-stub:
  // `runFixed` gains an optional named `bool overrunOk = false`.
tests:
  - file: tool/agentctl/test/chain/presentation/agents/agent_launcher_test.dart
    cases:
      - "runFixed with overrunOk returns a budget_exceeded outcome instead of halting (A28)"
      - "runFixed with overrunOk still halts on a missing result of any other kind (A28)"
      - "runFixed without overrunOk halts on a budget_exceeded run as today (A28)"
passes_at_red:
  - "runFixed with overrunOk still halts on a missing result of any other kind (A28)"
  - "runFixed without overrunOk halts on a budget_exceeded run as today (A28)"
exemplar: tool/agentctl/test/chain/presentation/agents/agent_launcher_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/agent_launcher_test.dart test/chain/presentation/agents/agent_launcher_run_agent_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): runFixed may return an overrun run"
---
# 03-01 · Overrun result

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/review_split|review split]].

## Goal

A caller that can do something with an overrun, the quality review, learns of it instead of
halting (A28).

## Do

- `agent_launcher.dart`, `runFixed`: with `overrunOk`, an outcome with `structured == null` and
  `subtype == 'budget_exceeded'` is returned. Every other missing result halts as today, and so
  does an overrun without the flag.
- The doc comment says the caller must check `structured` when it passes `overrunOk`.
- Tests use `LauncherHarness` with its runner answering a `budget_exceeded` result with no
  structured output, as the file's `runFixed` cases set it up.

## Don't

- Don't pass `overrunOk` from any caller yet: step 03-03 does.
- Don't change `runAgent`.
