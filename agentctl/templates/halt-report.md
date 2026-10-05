## ⛔ Chain run halted

**Where:** {{where}}
**Why:** {{reason}}

{{details}}

### To continue

1. Fix it by hand on `{{branch}}` in the worktree `{{worktree}}`.
2. Commit the fix with these trailers (the last paragraph of the message):
   ```
   Agent-Topic: {{topic}}
   Agent-Chain: {{chain}}
   Agent-Step: {{step}}
   Agent-Phase: human
   ```
3. Run `just chain TOPIC={{topic}} N={{chain}}` again. The orchestrator re-runs this phase's gate
   and carries on from there. On a `review/…` step your commit resolves the finding outright;
   the chain gate after the review verifies it. A re-run with nothing changed stops at once;
   `RETRY=1 just chain TOPIC={{topic}} N={{chain}}` runs it anyway.

<sub>Ledger: `{{ledger}}` · Gate reports: `.agent/runs/{{topic}}/`</sub>
