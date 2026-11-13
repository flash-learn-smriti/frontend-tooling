---
id: 01-06
title: The disputes note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "Decisions > acceptance examples > step text" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_disputes.md'
  - 'test "$(grep -l -F "Arbiter.arbitrateGate" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_disputes.md'
  - 'grep -q "\[\[workflow_disputes" docs/workflow/agentic_workflow.md'
  - '! grep -F "Second test dispute" docs/workflow/*.md'
  - '! grep -F "Anyone else" docs/workflow/workflow_roles_and_models.md'
  - '! grep -F "## Disputes" docs/workflow/workflow_roles_and_models.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for test and gate disputes"
---
# 01-06 · Disputes

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_disputes.md` says who may dispute a test or a gate, who rules, what
each ruling does and when disputes halt.

## Do

- Create `docs/workflow/workflow_disputes.md` in the concept-note shape, with
  `## Test disputes`, `## Gate disputes`, `## Other disputes` and `## Limits`. The order of
  authority `Decisions > acceptance examples > step text` is written once, verbatim, under
  *Test disputes*. *Limits* names `disputes_per_step` and says the arbiter gets the disputed
  test's output and cannot run tests. The spec-wrong ruling names the amendment in plain text
  (01-07 links it). *Other disputes* links `[[workflow_ladder#Attempts]]` for how the ladder
  climbs after one.
- Move in `workflow_chain_run`'s *Test disputes* (its diagram fixed: an accepted amendment
  continues green with a red-fix and doesn't halt), `planning.md`'s **Test disputes** and
  **Gate disputes** bullets, and the `## Disputes` paragraph 01-05 left in
  `workflow_roles_and_models`. Correct while moving (plan **Facts** → *Disputes*): red and
  check disputes are arbitrated, and which roles ride on the gate result.
- Replace each source with one line and a link. `feature_runbook`'s halt table: the "Second
  test dispute" row becomes "A dispute past `disputes_per_step`", linking
  `[[workflow_disputes#Limits]]`. Add rows for a second `spec_wrong`, a refused amendment and
  two disputes in a row, each with what to do. The first two name the amendment in plain text
  only (01-07 links them).
- Add a `workflow_disputes` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't describe what the plan-amender may change, or how many amendments a step gets: 01-07
  owns its limits. Don't write the words "one amendment per step" anywhere.
- Don't write how many disputes `disputes_per_step` allows (D8).
