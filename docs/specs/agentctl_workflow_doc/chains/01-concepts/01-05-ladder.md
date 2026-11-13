---
id: 01-05
title: The ladder note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D8, D12, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "Sonnet low → medium → high → Opus medium → Opus high" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_ladder.md'
  - 'test "$(grep -l -F "GateOutcome.fingerprint" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_ladder.md'
  - 'grep -qx "## Start rungs" docs/workflow/workflow_ladder.md'
  - 'grep -q "\[\[workflow_ladder#Start rungs" docs/workflow/agentic_workflow.md'
  - '! grep -F "phase_tokens" docs/guides/planning.md docs/workflow/workflow_enforcement.md docs/workflow/workflow_roles_and_models.md'
  - '! grep -F "step_gate_minutes" docs/workflow/workflow_enforcement.md'
  - '! grep -F "## Escalation ladder" docs/workflow/workflow_roles_and_models.md'
  - '! grep -F "workflow_roles_and_models#Escalation ladder" docs/workflow/*.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for the ladder and budgets"
---
# 01-05 · Ladder

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_ladder.md` says how a failing phase climbs, when it stops, and the
budgets that bound it.

## Do

- Create `docs/workflow/workflow_ladder.md` in the concept-note shape, with `## Rungs`
  (the shape `Sonnet low → medium → high → Opus medium → Opus high` verbatim, from `ladder:`),
  `## Start rungs` (`roles:`), `## Attempts`, `## Same failure`, `## Diagnosis` and
  `## Budgets`. *Budgets* covers `run_tokens`, `phase_tokens`, the chain budget and the
  watchdog keys `agent_idle_minutes`, `agent_max_minutes`, `step_gate_minutes` and
  `workspace_gate_minutes`, by name only (D8).
- Move in `workflow_roles_and_models`' *Escalation ladder* and *When the gate fails the same
  way*. Its dispute paragraph stays behind under a `## Disputes` heading for 01-06. Leave one
  line linking `[[workflow_ladder]]`. Correct while moving: one attempt after a dispute or
  `agent_blocked` (plan **Facts** → *Ladder and budgets*).
- Replace with links: `planning.md` *A chain run*'s **Escalation ladder** and **Budgets**
  bullets; `workflow_enforcement` rules 9 and 11 (the mechanism stays one line each);
  `workflow_terminology`'s **Rung** and **Budget** rows, retargeting its
  `workflow_roles_and_models#Escalation ladder` link. In `feature_runbook`'s "step too big"
  bullet, keep the action, link the facts, and add in plain text that a self-hosted run reads
  `config.yaml` from the trusted root (01-11 links it).
- `agentic_workflow` requirement 3: add the test-writer clause linking
  `[[workflow_ladder#Start rungs]]` (D12). Add a `workflow_ladder` row to *Where to read next*.

## Don't

- Don't move the dispute rulings: 01-06 owns them. This note owns only how the ladder climbs
  after a dispute (`disputeOrClimb`, under *Attempts*), which 01-06 links.
- Don't link the `## Disputes` heading left in the roles note: it is temporary and 01-06
  deletes it.
- Don't write a budget's or a timeout's value (D8).
