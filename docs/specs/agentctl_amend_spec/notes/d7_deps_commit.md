---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D7
---
# D7 · amended deps get their own commit

Added deps are applied and committed as `Agent-Phase: deps` (staged with `CommitScope.include`) before the `amend` commit. So the check gate's pubspec guard, which skips `deps` commits, still holds, and `amend` stays the step's last commit for the resume rule. *(planner)*
