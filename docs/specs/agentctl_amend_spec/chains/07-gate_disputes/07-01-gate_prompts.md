---
id: 07-01
title: "The prompts of a gate dispute"
packages: [tool/agentctl]
tdd: strict
version: 0.90.0
decisions: [D19, D20, D14]
read: []
files:
  - tool/agentctl/prompts/arbiter.md
  - tool/agentctl/prompts/fixer.md
  - tool/agentctl/prompts/test-writer.md
tests:
  - file: tool/agentctl/test/prompts_test.dart
    cases:
      - "the arbiter prompt rules a gate dispute spec_wrong only when files: or passes_at_red: must grow (A19)"
      - "the fixer prompt names outside_files and disputes a file the Do list forces to change (A19)"
      - "the test-writer prompt disputes cases an earlier step already made pass (A19)"
exemplar: tool/agentctl/test/prompts_test.dart
verify:
  - "cd tool/agentctl && dart test test/prompts_test.dart"
forbid: ['tdd-stub']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the prompts of a gate dispute"
---
# 07-01 · Gate prompts

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]] ·
[[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

The test-writer and the fixer know when a gate they can't honestly pass is the plan's fault, and
the arbiter knows how to rule it (A19).

## Do

- `prompts/arbiter.md`: a new `## Gate disputes` section. The disputing agent is the test-writer
  (red gate) or the fixer (check gate), and the brief holds the gate's result from the
  orchestrator's own run. `spec_wrong` only when the step must name more: cases that honestly
  pass because an earlier step built the behaviour (for `passes_at_red:`), or a file the **Do**
  list forces to change (for `files:`); say which in `instructions`. Anything else is
  `implementer_wrong`, its `instructions` telling the agent what to do instead; `test_wrong` is
  never a gate ruling.
- `prompts/fixer.md`: a bullet for `outside_files`. Undo the change to an unlisted file unless
  the step's **Do** forces it; then return `test_dispute` naming the file and the **Do** bullet.
  Reword "a second agent agreeing halts the run for a human": at the check gate the arbiter rules
  on a dispute; elsewhere a second agent agreeing halts the run.
- `prompts/test-writer.md`, under **Check**: a case under `already_passing` that passes because an
  earlier step built the behaviour is disputed (`test_dispute`, naming the cases and that step),
  never rewritten to fail.
- Tests assert phrases: `## Gate disputes`, `` `passes_at_red:` `` and `` `files:` `` in the
  arbiter; `outside_files` and `test_dispute` in the fixer; `already_passing` and `earlier step`
  in the test-writer. Build the marker as `'tdd-' 'stub'` if a case needs it.

## Don't

- Don't write the stub marker text in any prompt: the green gate's stub scan reads them
  (planner lessons, 2026-10-07).
- Don't change the arbiter's text from step 05-01 beyond adding the new section.
