---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D11
---
# D11 · The merged-PR guard

Only a merged `feat-<topic>` → `dev` PR proves a spec finished, asked through `GitHubRepositoryInterface.findPr` as `featureFinish` does; the Status cell and `actual_days` are not read. No PR, an unmerged one or a failed call refuses; `--force` skips the call. A folder without `plan.md` or `requirements.md` is refused first. (user: no objection)
