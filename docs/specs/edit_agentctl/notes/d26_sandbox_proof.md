---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D26
---
# D26 · Sandbox proof

01-10 runs the full agentctl suite inside the gate sandbox with the flag and fixes the test environment it needs (git identity, `HOME`), recording the result in `docs/workflow/workflow_sandbox_findings.md`. *(planner)*
