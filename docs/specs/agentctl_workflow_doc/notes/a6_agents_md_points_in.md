---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A6
---
# A6 · tool/agentctl/AGENTS.md points into the notes

Given chain 02 finished, when the `docs/workflow/workflow_*.md` paths named in `tool/agentctl/AGENTS.md` are collected, then they include every note listed in A2, and each named path exists: `for p in $(grep -o "docs/workflow/[a-z_]*\.md" tool/agentctl/AGENTS.md); do test -f "$p"; done` exits 0. Its existing rule sections (Layout, Line cap, Errors, Composition root, Rules) are still there.

## Decisions

D11.
