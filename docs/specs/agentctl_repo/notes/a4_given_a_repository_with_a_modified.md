---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A4
---
# A4 · Given a repository with a modified

Given a repository with a modified, an added, a deleted, a renamed and an untracked file, when `GitRepository.dirty()` and `changesSince('HEAD')` run, then they return the same paths and `Change` values `Git.dirty()` and `Git.changesSince` return today; a failing git command returns `Left(Failure.gate('git <args> failed: <stderr>'))`.
