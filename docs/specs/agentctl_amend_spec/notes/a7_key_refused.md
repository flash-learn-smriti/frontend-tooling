---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A7
---
# A7 · a changed frontmatter key is refused

Given a step file and an edit of it, when the edit changes `stubs:`, `packages:`, any other key but `tests`, `deps`, `files` and `passes_at_red`, or adds or removes a key, then each such key gets `<path>: amends <key>:`. An edit that changes only the body, `tests:` cases, and `files:` and `passes_at_red:` entries gets none.

## Decisions

D4.
