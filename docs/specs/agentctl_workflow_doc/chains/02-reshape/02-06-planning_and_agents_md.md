---
id: 02-06
title: The planning guide and agentctl's AGENTS.md
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D2, D10, D11, D16]
read: []
verify:
  - '(for h in "Milestones" "The feature lifecycle" "The spec folder" "Units of work" "Step files" "Dependencies and versions" "Step size" "Human chains" "Self hosting" "A chain run" "Rules every agent runs under" "Halts, resuming, rolling back"; do grep -qx "## $h" docs/guides/planning.md || exit 1; done)'
  - '! grep -E "specs/(edit_agentctl/notes/(refactor_mode|trusted_root|self_hosting)|agentctl_amend_spec/notes/amendment_limits)" docs/guides/planning.md'
  - '(for n in gates phases tdd_modes roles_and_models ladder disputes amendment review dependencies enforcement self_hosting architecture; do grep -q "docs/workflow/workflow_$n.md" tool/agentctl/AGENTS.md || exit 1; done)'
  - '(for p in $(grep -o "docs/workflow/[a-z_]*\.md" tool/agentctl/AGENTS.md); do test -f "$p" || exit 1; done)'
  - '(for h in "## Layout" "## Line cap" "## Errors" "## Composition root" "## Rules"; do grep -q "^$h" tool/agentctl/AGENTS.md || exit 1; done)'
  - '! grep -F "6 × 1,200" docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs: the planning guide states the plan; agentctl's AGENTS.md points into the notes"
---
# 02-06 · Planning guide and AGENTS.md

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step.

## Goal

`planning.md` states what a plan says, correctly, and links the run. `tool/agentctl/AGENTS.md`
points an agent changing agentctl at the right note.

## Do

- `docs/guides/planning.md`, a last pass with the fixes from plan **Facts** → *Planning guide*:
  - which formats `plan-check` accepts;
  - `version:` is required on each chain's first step per package, human steps included;
  - how the brief is estimated (`plannedCaseChars` per case) and the test-writer brief check;
  - human steps skip the size rules;
  - `plan-check` validates but doesn't require `exemplar:`;
  - a `characterize` step may list no `files:`.
- `planning.md` *A chain run* and *Rules every agent runs under*: what is left becomes a few
  lines of links to the concept notes. Keep every heading.
- `tool/agentctl/AGENTS.md`: add `## Read these when` after the intro, a table of task → note
  by repository path (`docs/workflow/workflow_<name>.md`), one row per concept note. Keep
  every existing section (D11). Fix any claim in it the architecture note contradicts.

## Don't

- Don't wikilink from `AGENTS.md`: outside the vault it takes repository paths.
- Don't move the step frontmatter reference or `## Step size` out of `planning.md` (D2).
