---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A18
---
# A18 · Given human step 05-01 declares version

Given human step 05-01 declares `version:`, when `agentctl step-deps agentctl_dep 05-01`
runs, then it applies it as the deps phase would and commits with `Agent-Topic`, `Agent-Chain`,
`Agent-Step` and `Agent-Phase: deps`; a second run reports it already applied and commits
nothing; a step with neither key reports nothing to apply; an agent step is refused.
