---
id: 01-10
title: The protected-paths list
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D3, D16, D17, D18]
read: []
verify:
  - 'grep -qx "## Protected paths" docs/workflow/workflow_enforcement.md'
  - 'test "$(grep -l -F melos.yaml docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_enforcement.md'
  - 'grep -q "\[\[workflow_enforcement#Protected paths" docs/guides/planning.md'
  - '! grep -E "Agents can never write .tool/." docs/guides/planning.md'
  - '! grep -F "read-only to agents" docs/guides/planning.md'
  - '! grep -F "Workspace.git" docs/workflow/workflow_enforcement.md'
  - '! grep -E "agentctl gen., which" docs/workflow/workflow_enforcement.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one protected-paths list"
---
# 01-10 · Protected paths

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`workflow_enforcement` holds the one list of what no agent may write. Every doc that lists
protected paths links it instead.

## Do

- In `docs/workflow/workflow_enforcement.md`, add `## Protected paths`: every entry of
  `protectedPaths` (`melos.yaml` among them), the extra denies (every
  `**/analysis_options.yaml`, the pubspec files as a link to
  `[[workflow_dependencies#The pubspec guard]]`, `docs/specs/*`), and the self-hosting
  exception in plain text (01-11 links it). Bring its frontmatter and an **In the code** and a
  **Why** heading to the concept-note shape.
- Correct the rules (plan **Facts** → *Protected paths*):
  - rule 1 lists the paths through a link to the heading;
  - rule 3 adds the self-hosting `post_edit.sh` scope;
  - rule 8 adds `tool/agentctl`;
  - rule 13 names `dart run tool/agentctl/bin/gen.dart <package>`;
  - `Workspace.git` becomes `GitRepositoryInterface`;
  - the trust diagram's `tool/ · docs/ · justfile` becomes "protected paths".
- `planning.md` *Human chains*: its first sentence becomes "Agents can never write the
  `[[workflow_enforcement#Protected paths|protected paths]]`". Its *Rules every agent runs
  under* sandbox and read-only bullets become one link each.
- Make sure `agentic_workflow`'s *Where to read next* row for `workflow_enforcement` mentions
  the protected paths.

## Don't

- Don't touch the *Self hosting* paragraphs at the top of the note: 01-11 moves them.
- Don't rename the note or its *Trust boundaries* and *Rules* headings (D3).
