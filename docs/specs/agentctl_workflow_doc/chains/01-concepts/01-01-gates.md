---
id: 01-01
title: The gates note
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.95.1
decisions: [D1, D2, D8, D9, D16, D17, D18]
read: []
verify:
  - 'test -f docs/workflow/workflow_gates.md'
  - 'test "$(grep -l -F wrong_reason docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_gates.md'
  - 'test "$(grep -l -F golden_setup docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_gates.md'
  - 'grep -q "\[\[workflow_gates" docs/workflow/agentic_workflow.md'
  - '! grep -F "already_passing" docs/workflow/workflow_chain_run.md docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for the gates"
---
# 01-01 · Gates

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_gates.md` is the one place that says what each `agentctl` gate checks.
Every other doc links its heading.

## Do

- Create `docs/workflow/workflow_gates.md` in the concept-note shape. Give it one heading per
  gate: `## red`, `## green`, `## snap`, `## polish`, `## check`, `## chain gate`,
  `## quick`, `## bench`, `## docs-check`. Each says what the gate checks, its verdict keys
  (`already_passing`, `wrong_reason`, `unclassified`, `golden_setup`, `cached`,
  `packages_run`, `failing_at_base`) and which failures halt without a fixer. End with
  **In the code** and **Why**.
- Move the content in from: the **Gate** column of `workflow_chain_run`'s per-step table;
  item 1 of its *Chain gate, review and wrap-up* (the chain gate and bench); the `quick` flags
  in its review-fixes bullets (`--since`, `--require-new-test`, `--allow-removed`);
  `workflow_enforcement` rules 4 and 7; and the **Gate** column of `planning.md`'s
  *A chain run* table.
- Correct while moving (plan **Facts** → *Gates*): `check`'s halts without a fixer and its
  two extra fixer cases; `failing_at_base`; a red `tool/agentctl` halting when not self
  hosting. For the chain gate's self-hosting additions write only a plain pointer ("under self
  hosting it runs more, see self hosting"): 01-11 owns them and links it.
- Replace each source with a link: a cell `[[workflow_gates#red|red]]` and so on, a one-line
  chain-gate item, and rules 4 and 7 reading `[[workflow_gates#chain gate]]`. In
  `workflow_terminology`, the **Gate** and **green** rows become one line plus a link. The
  Gate row adds that a human may overrule one verdict, in plain text (02-02 links it).
- Add a `workflow_gates` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't write the timeout values: the watchdog keys move in 01-05, by name only (D8).
- Don't move the per-step **Agent** column or the state diagram: 01-02 owns the phases.
- Don't describe overrides here beyond one link line: `workflow_resumability` owns them (D3).
