---
id: 08-02
title: "planning.md describes the gate fixes"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D15, D22, D23, D24, D25, D27, D29]
read: []
verify:
  - "grep -q 'failing_at_base' docs/guides/planning.md"
  - "grep -q 'barrel.dart' docs/guides/planning.md"
  - "grep -q 'human commit' docs/guides/planning.md"
  - just docs-check
commit: "docs: planning.md describes the gate fixes"
---
# 08-02 · The planning guide's gate fixes

Part of [[specs/agentctl_amend_spec/plan|plan]] · a [[specs/agentctl_amend_spec/notes/human_chain|human chain]] step ·
[[specs/agentctl_amend_spec/notes/agent_changes|agent changes]] · [[specs/agentctl_amend_spec/notes/base_failures|base failures]] ·
[[specs/agentctl_amend_spec/notes/review_split|review split]].

## Goal

The planning guide says what the check gate, the budgets, the chain gate and the quality review
now do, so a planner sizes and scopes steps for them.

## Do

- `docs/guides/planning.md`, the **`files:`** bullet: a `barrel.dart` needs no listing only beside
  a listed file; an import-only edit of a listed part's library is in scope; the gate judges what
  the step's agents left changed against the step base.
- **Budgets**: a human fix commit restarts the phase's budget; a run stopped at what the phase had
  left halts naming the phase budget, and only a run stopped at `run_tokens` counts as an overrun.
- The chain gate paragraph: a failing test that also fails at the chain base is reported under
  `failing_at_base` and fails nothing; and a quality batch whose reviewer overruns is reviewed
  once more in two halves.
- The **A chain run** table's `check` row: "judged on what the step's agents changed" becomes
  their net change.

## Don't

- Don't restate a spec note's wording: copy nothing from a note into the guide.
- Don't describe the amendment here: step 08-01.
