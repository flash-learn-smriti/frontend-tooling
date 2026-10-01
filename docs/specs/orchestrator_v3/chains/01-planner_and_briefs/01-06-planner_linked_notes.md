---
id: 01-06
title: planner, critic and vault docs adopt linked notes
goal: G2
packages: [tool/agentctl]
tdd: none
runner: human
workspace_red_ok: false
decisions: [D2, D3, D4, D5, D7]
read: [.claude/skills/plan-feature/SKILL.md, .claude/agents/plan-critic.md, docs/guides/planning.md, docs/guides/documentation.md, tool/agentctl/prompts/test-writer.md, tool/agentctl/prompts/implementer.md]
verify: ["just docs-check", "just plan-check TOPIC=orchestrator_v3"]
forbid: []
commit: "docs(workflow): planner writes linked spec notes"
---
# 01-06 · Planner adopts linked notes

Part of [[specs/orchestrator_v3/plan|plan]] · goal G2 · rules in [[specs/orchestrator_v3/notes/linked_notes|linked notes]] and [[specs/orchestrator_v3/notes/human_chain|human chain]].

## Goal

The planner writes spec notes and links them the way this spec does, the critic checks it, and agents know linked notes arrive in their brief.

## Do

- `.claude/skills/plan-feature/SKILL.md` Phase 3: a **Notes** paragraph — create `notes/<snake>.md` (frontmatter `tags: [spec-note]`, `topic`, `kind`) for every entity, component, rule or term used across ≥ 3 files; link path-qualified on first mention per file; Facts keeps only what isn't about a note; the plan-check rule exists and fails the hand-off.
- Same skill: `runner: human` for steps under protected paths (`tool/`, `.claude/`, `docs/`, `justfile`, root `pubspec.yaml`), whole chains only; link the [[specs/orchestrator_v3/notes/human_chain|human chain]] procedure from the plan.
- Same skill: when refining requirements.md, link notes from the requirement text too, and keep each acceptance example on one bullet (continuation lines allowed).
- `.claude/agents/plan-critic.md`: new check 7 **Links** — an entity repeated across files without a note, a note nobody links, a note duplicating another, a step whose Do needs a note's facts but doesn't link it.
- `docs/guides/planning.md`: spec folder gains `notes/`; step frontmatter example gains `runner: human # optional; agent (default) | human`; one paragraph on human chains; briefs inline linked notes.
- `docs/guides/documentation.md`: `specs/<topic>/notes/` in the folder rules, the `spec-note` frontmatter, "link spec notes with the full `specs/<topic>/notes/<name>` path — a short form is ambiguous across topics".
- `docs/_templates/spec_note.md`: the note template (frontmatter + `# Title`, definition, where it lives, facts, governing decisions).
- `docs/bases/notes.base`: files in `specs` tagged `spec-note`; columns topic, kind; grouped by topic.
- `tool/agentctl/prompts/test-writer.md` and `implementer.md` "brief" sentence: the brief also holds the linked spec notes — don't open them again.

## Don't

- Don't restate `docs/guides/planning.md` inside the skill; point to it.
- Don't touch `docs/specs/improve_identification/`.
