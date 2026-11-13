---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D14
---
# D14 · The sandbox findings stay dated history

In `workflow_sandbox_findings`:
- the findings are not rewritten;
- finding 29 names the current symbol (`ProcessControl.nestedUsernsBlocked`);
- finding 30 joins the *Findings by theme* table;
- *Verified agent sandbox baseline* is replaced by one paragraph pointing at `agentctl sandbox-settings <role>`, which prints the live settings;
- *Verify before building* is deleted, because the GitHub calls it lists have run on every feature since. (user: no objection)
