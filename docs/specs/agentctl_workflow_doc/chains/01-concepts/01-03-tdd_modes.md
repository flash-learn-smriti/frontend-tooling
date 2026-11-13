---
id: 01-03
title: The tdd modes note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D10, D13, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "every test case name the package had" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_tdd_modes.md'
  - 'grep -q "\[\[workflow_tdd_modes" docs/workflow/agentic_workflow.md'
  - 'grep -q "\[\[workflow_tdd_modes#refactor" docs/guides/planning.md'
  - 'grep -q "\[\[workflow_tdd_modes#refactor" docs/guides/testing.md'
  - '! grep -F "refactor_mode" docs/guides/planning.md'
  - '! grep -F "It can''t edit tests" docs/workflow/*.md docs/guides/planning.md'
  - '! grep -F "the implementer never touches tests" docs/workflow/workflow_enforcement.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for the tdd modes"
---
# 01-03 · tdd modes

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_tdd_modes.md` says what the run does for each `tdd:` value.
`planning.md` keeps only when to choose each mode and what `plan-check` requires.

## Do

- Create `docs/workflow/workflow_tdd_modes.md` in the concept-note shape, with
  `## strict`, `## behaviour`, `## none`, `## characterize`, `## refactor`. Each says
  which phases run (link `workflow_phases` headings), who may edit tests, and what halts.
  `## refactor` holds the signature phrase verbatim: `every test case name the package had`.
- Move in from `planning.md` *Step files* (the `tdd` bullet) every sentence about the run,
  and leave the when-to-pick sentences and the `plan-check` rules in place, plus a link per
  mode. Replace its `specs/edit_agentctl/notes/refactor_mode` link with
  `[[workflow_tdd_modes#refactor|tdd: refactor]]`. Correct while moving: `plan-check` does
  not enforce "characterize changes no `lib/` file" (plan **Facts** → *tdd modes*).
- Replace with links: `workflow_chain_run`'s two `tdd:` rules bullets (if 01-02 left any),
  and the plain tdd text in `workflow_phases`.
- `workflow_enforcement` rule 8: "the implementer never touches tests" becomes "the
  implementer edits tests only under `[[workflow_tdd_modes#refactor|tdd: refactor]]`".
- `docs/guides/testing.md`, the "Tests are frozen once red is committed" bullet: add the
  refactor exception as a link (D13). Nothing else in `testing.md` changes here.
- Add a `workflow_tdd_modes` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't edit `docs/specs/edit_agentctl/notes/refactor_mode.md`: it is history (D10). Link it
  under **Why**.
- Don't move the property-test rules from `testing.md`: it stays the guide for writing them.
