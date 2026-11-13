---
id: 01-09
title: The dependencies note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F pubspec_overrides.yaml docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_dependencies.md'
  - 'test "$(grep -l -F pubspecProblems docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_dependencies.md'
  - 'grep -q "\[\[workflow_dependencies" docs/guides/planning.md'
  - 'grep -q "\[\[workflow_dependencies" docs/workflow/agentic_workflow.md'
  - 'grep -q "STEP=" docs/workflow/workflow_dependencies.md'
  - '! grep -F "**The deps phase**" docs/guides/planning.md'
  - '! grep -F "**The pubspec guard**" docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for declared dependencies"
---
# 01-09 · Dependencies

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_dependencies.md` says how a step's `deps:` and `version:` reach the
pubspecs, and how agents are kept out of them. `planning.md` keeps only the grammar.

## Do

- Create `docs/workflow/workflow_dependencies.md` in the concept-note shape, with
  `## The deps phase`, `## Versions`, `## The pubspec guard`, `## What agentctl deps accepts`
  and `## Human steps`. *Human steps* gives `just step-deps TOPIC=<topic> STEP=<CC-SS>` and
  `agentctl step-deps`.
- Move in `planning.md` *Dependencies and versions*' **The deps phase** and **The pubspec
  guard** bullets, and its *Rules* **Version bumps** bullet. Keep the `deps:`, `version:` and
  `## Versions` grammar bullets, and link the note once. State the deps phase's pub commands
  once (plan **Facts** → *Declared dependencies*).
- Move in from `workflow_enforcement` the paragraph after the trust-boundaries diagram (the
  deps phase, the hooks, `pubspecProblems`) and rule 1's list of what `agentctl deps`
  accepts. Leave one line and a link in each.
- Replace with links: `workflow_phases#deps`'s pub detail, and the implementer's
  `pubspec.yaml` note in `workflow_roles_and_models`.
- Add a `workflow_dependencies` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't move the `deps:` grammar out of `planning.md`: a plan says it (D2).
- Don't leave the literal `pubspec_overrides.yaml` in `workflow_enforcement`: link
  `[[workflow_dependencies#The pubspec guard]]`.
