---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D3
---
# D3 · Import-only edits

A prerequisite `check` change on `dev`: in a `tdd: refactor` step a file outside `files:` whose diff only changes `import`/`export` directives is not reported. Not a step of this plan. (user)
