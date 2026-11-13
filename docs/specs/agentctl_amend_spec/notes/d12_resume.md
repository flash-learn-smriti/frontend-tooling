---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D12
---
# D12 · resume

Two gaps are closed. A step whose last commit is `amend` runs its red-fix before green climbs, when the amendment answered a green dispute. Green seeds its ruling section from the step's last `disputes.json` entry that is not a gate dispute, which also stores `amendment: {sha, summary}`, for every verdict ([[specs/agentctl_amend_spec/notes/ruling_text|ruling text]]). After a gate dispute's amend commit, the next phase that runs re-runs its gate first, as after a human commit: red when the step has no red commit, check when green is done. Resuming an interrupted red-fix *session*, and seeding a red or check ruling on resume, stay out. (user; planner: the gate part)
