---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D12
---
# D12 · Requirement 3 keeps its wording

Requirement 3 of `agentic_workflow` ("escalation … is earned by failing a gate, not assumed up front") stays. One clause is added after it: the test-writer starts at a higher rung (`roles:` in `config.yaml`), linked to `[[workflow_ladder#Start rungs]]`. (user: no objection)
