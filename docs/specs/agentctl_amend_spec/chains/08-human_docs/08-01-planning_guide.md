---
id: 08-01
title: "planning.md describes the amendment"
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.90.1
decisions: [D15, D19]
read: []
verify:
  - "grep -q 'plan-amender' docs/guides/planning.md"
  - "grep -q 'Gate disputes' docs/guides/planning.md"
  - "! grep -n 'spec wrong → a .spec-defect.' docs/guides/planning.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_amend_spec
commit: "docs: planning.md describes the plan amendment"
---
# 08-01 · The planning guide

Part of [[specs/agentctl_amend_spec/plan|plan]] · a [[specs/agentctl_amend_spec/notes/human_chain|human chain]] step ·
[[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

The planning guide tells a planner what happens when the arbiter rules the spec wrong, and
when the red or the check gate is disputed.

## Do

- `docs/guides/planning.md`, **Test disputes** bullet: replace "spec wrong → a `spec-defect`
  issue and a halt" with the amendment. The plan-amender (Opus) edits the disputed step and later
  steps of its chain within the limits, and the orchestrator commits it as `Agent-Phase: amend`.
  The step then continues as after `test_wrong`, and an `amended` spec-defect issue links the
  commit. A refused amendment, or a second `spec_wrong` in the step, halts as before.
- Link the limits by their headline only (paths, keys, outline, 40 changed lines), not their text.
- A **Gate disputes** bullet after it: the test-writer at red and the fixer at check may
  dispute; the arbiter rules from the gate's own result; `spec_wrong` adds the forgotten cases to
  `passes_at_red:` or the forgotten file to `files:` and the gate runs again; anything else goes
  back to the ladder. `disputes_per_step` counts both kinds.
- **A chain run** table: no new row (amend is not a phase of every step). Name it in the
  bullets, and in the `red` and `check` rows say a dispute is arbitrated.

## Don't

- Don't rewrite `docs/workflow/*` here: step 08-03.
- Don't describe the gate fixes here: step 08-02.
- Don't restate the limits' wording: copy nothing from a spec note into the guide.
