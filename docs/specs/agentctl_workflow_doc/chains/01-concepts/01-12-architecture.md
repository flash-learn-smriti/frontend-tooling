---
id: 01-12
title: The architecture note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D11, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F AgentctlCommand docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_architecture.md'
  - 'grep -q "tool/agentctl/AGENTS.md" docs/workflow/workflow_architecture.md'
  - 'grep -q "\[\[workflow_architecture" docs/workflow/agentic_workflow.md'
  - '! grep -F "## Implementation" docs/workflow/agentic_workflow.md'
  - '! grep -rF "lib/src/orchestrator" docs/workflow docs/guides/planning.md'
  - '! grep -rF "lib/src/commands/" docs/workflow docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for agentctl's architecture"
---
# 01-12 · Architecture

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_architecture.md` explains how `tool/agentctl` is put together, for a
human about to change it. The stale *Implementation* table is gone.

## Do

- Create `docs/workflow/workflow_architecture.md` in the concept-note shape (D11), with:
  - `## Areas`: what each of `core` and the eight areas does;
  - `## A chain run in code`: the run's classes and the `run` DI scope;
  - `## Commands`: the runner and `AgentctlCommand`;
  - `## Adding a phase, gate, command or role`;
  - `## Tests`: unit tests, the smoke flows and their harness, and the fakes under `test/support`.

  It names symbols and area folders (plan **Facts** → *Architecture*), and points at
  `tool/agentctl/AGENTS.md` by repository path for the layout and import rules.
- Delete `agentic_workflow`'s `## Implementation` table, and point a line at
  `[[workflow_architecture]]` instead. In its opening paragraph, replace `[[#Implementation]]`
  with `[[workflow_architecture]]`, or docs-check fails on the self-link. Add a `workflow_architecture` row to *Where to read
  next*.
- Replace with links any other code-layout passage left in `docs/workflow/`. Leave a symbol
  that names a mechanism (such as `Repo.commit`) where it is.

## Don't

- Don't restate `tool/agentctl/AGENTS.md`'s rules (D11). 02-06 adds its pointer table.
- Don't write file paths with line numbers, test counts or flow counts (D8).
