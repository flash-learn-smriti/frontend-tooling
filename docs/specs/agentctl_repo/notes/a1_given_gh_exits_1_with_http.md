---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A1
---
# A1 · Given gh exits 1 with HTTP

Given `gh` exits 1 with `HTTP 502` on `pr list`, when `GitHubRepository.findPr` runs without a retry, then it returns `Left(Failure.gate('gh pr list --head … failed: …', transient: true))`, and `orThrow()` on it throws a `GateError` with exactly that message and `transient: true` — today's text and flag.
