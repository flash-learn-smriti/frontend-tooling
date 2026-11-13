---
id: 01-02
title: The phases note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D9, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "A step''s phases, in order:" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_phases.md'
  - 'grep -q stateDiagram-v2 docs/workflow/workflow_phases.md'
  - '! grep -F stateDiagram-v2 docs/workflow/workflow_chain_run.md'
  - 'grep -q "\[\[workflow_phases" docs/workflow/agentic_workflow.md'
  - '! grep -F "red · green · snap · polish · check" docs/workflow/workflow_terminology.md'
  - '! grep -F "red → green → (snap) → polish → check" docs/workflow/feature_runbook.md'
  - '! grep -F "| **red** |" docs/workflow/workflow_chain_run.md'
  - '! grep -F "| red | test-writer" docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for the phases"
---
# 01-02 · Phases

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_phases.md` says which phases a step and a chain go through, who runs
each one and what each commits.

## Do

- Create `docs/workflow/workflow_phases.md` in the concept-note shape. Its opening holds the
  signature sentence, starting verbatim with `A step's phases, in order:` and naming `deps`,
  `red`, `green`, `snap`, `polish` and `check`.
  Give it one heading per phase: `## deps`, `## red`, `## red-fix`, `## green`, `## amend`,
  `## snap`, `## polish`, `## check`, `## check-fix`, `## done`. Each says when the phase
  runs, which role acts (plain text until 01-04) and its `Agent-Phase` commit, and links its
  gate (`[[workflow_gates#green]]`). Add `## Chain phases` for `start`, `plan`, `chain-gate`,
  `review`, `review-fix`, `review-defer` and `wrapup`, `## human` for the hand-fix commit, and
  `## Phase commits` for the drift-restore rule.
- Move in `workflow_chain_run`'s `stateDiagram-v2`, its per-step table's **Agent** and
  **Commit** columns (the deps row keeps only the phase name, and its pub detail waits for
  01-09; the green cell drops "It can't edit tests" for "tests are frozen except under
  refactor", plain text), and the phase-commit and tdd bullets of *Rules for the phases*. The
  halt-report bullet becomes a link to `[[workflow_resumability]]`. Fix the diagram (plan **Facts** →
  *Phases*): `refactor` skips red, `characterize` skips green, and the `amend` path.
  The tdd modes are plain text until 01-03.
- `workflow_chain_run`: the table and diagram go, replaced by one line linking
  `[[workflow_phases]]`. `planning.md` *A chain run*: the phase table goes, replaced by the
  same link.
- `workflow_terminology` (the **Phase** row, and the nesting diagram's phase node as plain
  text with `deps` added) and `feature_runbook` §5 ("Per chain: Per step …"): one phrase plus a
  link, with `deps` included. `workflow_resumability`'s trailer block (a code fence) reads
  `Agent-Phase: <phase>`, with a prose line below it linking `[[workflow_phases]]` for the
  values. Never put a wikilink inside a fence or a mermaid block.
- Add a `workflow_phases` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't restate what a gate checks: link `workflow_gates`.
- Don't explain the deps phase's pub commands: 01-09 owns them. Name the phase and link its
  heading here.
