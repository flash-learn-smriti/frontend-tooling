---
id: 05-01
title: "The plan-amender's prompt, and the arbiter's"
packages: [tool/agentctl]
tdd: strict
version: 0.88.0
decisions: [D4, D14]
read: []
files:
  - tool/agentctl/prompts/plan-amender.md
  - tool/agentctl/prompts/arbiter.md
tests:
  - file: tool/agentctl/test/prompts_test.dart
    cases:
      - "the plan-amender prompt names the 40-line cap, the keys it may change, the lists that only grow and cannot_amend (A19)"
      - "the plan-amender prompt is not empty and never holds the stub marker (A19)"
      - "the arbiter prompt sends spec_wrong to the plan-amender and no longer has a human fix the spec (A19)"
exemplar: tool/agentctl/test/prompts_test.dart
verify:
  - "cd tool/agentctl && dart test test/prompts_test.dart"
forbid: ['tdd-stub']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the plan-amender's prompt"
---
# 05-01 · Prompts

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]] ·
[[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]].

## Goal

The plan-amender knows its job and its limits, and the arbiter knows a `spec_wrong` ruling is no
longer a dead end (A19).

## Do

- In `test/prompts_test.dart`, make `_prompt` return `''` for a missing file, so a missing prompt
  fails on a value. Build the marker in the test as `'tdd-' 'stub'`, never as one literal.
- `prompts/plan-amender.md`, a new file, `# Role: plan-amender`. It says:
  - read-only, ruling from the spec's authority order (Decisions > acceptance examples > step text);
  - make the smallest edit that lets the ruling's side be right;
  - return the whole new content of each changed step file under `edits`, and a `summary` of what
    changed and why, which the commit, the issue and the next agents read;
  - each rule of the amendment limits, in its own words, including the exact phrases
    `` `tests:` cases ``, `` `deps:` ``, `` `files:` ``, `` `passes_at_red:` ``, `` `stubs:` ``,
    `only gain entries` and `40 changed lines`;
  - a dispute from the red or the check gate is settled by naming what the step forgot: the
    already-passing cases an earlier step built go into `passes_at_red:`, a file the **Do** list
    forces to change into `files:`;
  - return `status: cannot_amend`, with the reason as `summary`, when the fix needs anything
    outside them.
- `prompts/arbiter.md`: replace "The run halts and a human fixes the spec" (it wraps after "The") with "The
  plan-amender then proposes a minimal fix to the step's spec". Replace "(a human adds it to the
  plan)" with "(the plan-amender adds it to the step's `deps:`)".
- The arbiter test asserts `contains('plan-amender')` and `isNot(contains('a human fixes the spec'))`;
  the existing arbiter case keeps passing.

## Don't

- Don't write the stub marker text anywhere in either prompt: the green gate's stub scan reads
  them (planner lessons, 2026-10-07).
- Don't change any other prompt or `_base.md`.
