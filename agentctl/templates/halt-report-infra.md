## ⚠️ Chain run stopped: infrastructure

**Where:** {{where}}
**Why:** {{reason}}

{{details}}

### To continue

Nothing to fix by hand: the code and the commits are as they were. Run
`just chain TOPIC={{topic}} N={{chain}}` again, unchanged, once it works. The orchestrator carries on from the
last commit on `{{branch}}`.

<sub>Ledger: `{{ledger}}` · Gate reports: `.agent/runs/{{topic}}/`</sub>
