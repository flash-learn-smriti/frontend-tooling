---
id: 03-06
title: milestones vault folder and template
goal: G6
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D17]
read: [tool/agentctl/lib/src/commands/docs_check.dart, tool/agentctl/test/docs_check_test.dart, docs/guides/documentation.md]
tests:
  - file: tool/agentctl/test/docs_check_test.dart
    cases:
      - "a note in milestones is allowed"
      - "a milestone note without slug, start or the milestone tag is flagged"
verify: ["just agentctl-test", "just docs-check"]
forbid: []
commit: "feat(agentctl): milestones folder in the docs vault"
---
# 03-06 · `docs/milestones/`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G6 · format in [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]].

## Goal

Milestone notes are first-class vault notes: allowed, frontmatter-checked, templated and listed.

## Do

- `docs_check.dart`: add `milestones` to `_topFolders`; `_checkFrontmatter` for `milestones/*.md`: `slug`, `title`, `start`, `features` present and tag `milestone`.
- `docs/_templates/milestone.md`: the frontmatter shape from the [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]] note (one example feature) and the four body sections.
- `docs/bases/milestones.base`: files in `milestones` tagged `milestone`; columns title, start.
- `docs/guides/documentation.md`: folder list gains `milestones/`; frontmatter list gains milestones.
- `docs/home.md`: link the milestones base next to the specs base.

## Don't

- Don't add a placeholder milestone note — the folder appears with the first real one.
